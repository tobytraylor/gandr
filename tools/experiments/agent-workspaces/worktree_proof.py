#!/usr/bin/env python3
"""Disposable Git-worktree proof; never initializes Gandr's own repository."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
EXPERIMENT = ROOT / "tools/experiments/agent-workspaces"
PROOF = ROOT / "build/agent-workspaces/worktree-proof"
SDK = ROOT / "build/tool-dist"


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def snapshot(root):
    files = {}
    for base, dirs, names in os.walk(root, followlinks=False):
        dirs[:] = sorted(d for d in dirs if d not in (".git", "build", "__pycache__"))
        for name in sorted(names):
            if name == ".git":
                continue
            path = Path(base) / name
            if not path.is_file() or path.is_symlink():
                raise RuntimeError(f"unsupported source entry {path}")
            files[str(path.relative_to(root))] = {"sha256": sha(path), "mode": stat.S_IMODE(path.stat().st_mode)}
    return files


def write(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n")


def git(directory, *args):
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL="/dev/null")
    result = subprocess.run(["git", "-C", str(directory), *map(str, args)], env=env,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode:
        raise RuntimeError(f"git {args}: {result.stderr}")
    return result.stdout


def prepare():
    if PROOF.exists():
        raise RuntimeError(f"preserve prior experiment: {PROOF}")
    PROOF.mkdir(parents=True)
    repository = PROOF / "repository"
    shutil.copytree(ROOT / "templates/filesystem-site", repository)
    baseline = snapshot(repository)
    git(repository, "-c", "init.defaultBranch=main", "init")
    (repository / ".git/info/exclude").write_text("/build/\n")
    git(repository, "add", "--", ".")
    git(repository, "-c", "user.name=Workspace proof", "-c", "user.email=proof@example.invalid",
        "-c", "commit.gpgsign=false", "commit", "--no-verify", "-m", "Disposable sample baseline")
    commit = git(repository, "rev-parse", "HEAD").strip()
    for worker in ("a", "b", "integration"):
        git(repository, "worktree", "add", "--detach", PROOF / worker, commit)
        assert snapshot(PROOF / worker) == baseline
    write(PROOF / "baseline.json", {"commit": commit, "files": baseline})
    print(json.dumps({"proof": str(PROOF), "baseline": commit, "files": len(baseline),
                      "worktrees": [str(PROOF / x) for x in ("a", "b", "integration")]}))


def apply_changes(source, target, before):
    after = snapshot(source)
    changes = []
    current = snapshot(target)
    for relative in sorted(set(before) | set(after)):
        if before.get(relative) == after.get(relative):
            continue
        if current.get(relative) != before.get(relative):
            raise RuntimeError(f"conflict: {relative}")
        changes.append({"path": relative, "before": before.get(relative), "after": after.get(relative)})
    # Check the complete delta before making any changes. Inputs are cooperative
    # private worktrees, not a hostile or concurrently changing source service.
    for change in changes:
        dest = target / change["path"]
        if change["after"] is None:
            dest.unlink()
        else:
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / change["path"], dest)
    return changes


def finalize():
    if (PROOF / "report.json").exists():
        raise RuntimeError("preserve previous integration report")
    baseline = json.loads((PROOF / "baseline.json").read_text())
    before = baseline["files"]
    integration = PROOF / "integration"
    assert snapshot(integration) == before
    proposals = {}
    worker_reports = {}
    for worker, expected in (("a", "routes/about.gsx"), ("b", "routes/counter.gsx")):
        source = PROOF / worker
        report = json.loads((source / "build/worktree-gandr-proof.json").read_text())
        for relative, digest in report["artifacts"].items():
            assert sha(source / relative) == digest
        changes = apply_changes(source, integration, before)
        assert [c["path"] for c in changes] == [expected], changes
        proposals[worker] = changes
        worker_reports[worker] = report
        assert git(source, "rev-parse", "HEAD").strip() == baseline["commit"]
    integrated = snapshot(integration)
    # Every combined source byte comes from the reviewed worker deltas.
    write(PROOF / "proposals.json", proposals)
    command = [sys.executable, str(EXPERIMENT / "worktree_validation.py"), "--sdk", str(SDK),
               "--about", "worker-a", "--counter", "worker-b"]
    with (PROOF / "combined.log").open("w") as log:
        subprocess.run(command, cwd=integration, stdout=log, stderr=subprocess.STDOUT, check=True)
    assert snapshot(integration) == integrated
    assert snapshot(PROOF / "repository") == before
    assert snapshot(ROOT / "templates/filesystem-site") == before
    assert snapshot(PROOF / "a")["routes/counter.gsx"] == before["routes/counter.gsx"]
    assert snapshot(PROOF / "b")["routes/about.gsx"] == before["routes/about.gsx"]
    # Git starts new worktrees at committed HEAD. Seed the accepted uncommitted
    # delta explicitly; no worker commit or branch merge is needed.
    new = PROOF / "new-worker"
    git(PROOF / "repository", "worktree", "add", "--detach", new, baseline["commit"])
    assert snapshot(new) == before
    seeded = apply_changes(integration, new, before)
    assert len(seeded) == 2 and snapshot(new) == integrated
    assert git(PROOF / "repository", "rev-list", "--all", "--count").strip() == "1"
    assert git(integration, "rev-parse", "HEAD").strip() == baseline["commit"]
    status = git(integration, "status", "--porcelain", "--untracked-files=all")
    assert status.splitlines() == [" M routes/about.gsx", " M routes/counter.gsx"], status
    report = {"baselineCommit": baseline["commit"], "repositoryCommits": 1,
              "workerCommits": 0, "mergesRebasesPushes": 0,
              "proposals": proposals, "workerProofs": worker_reports,
              "combinedProof": json.loads((integration / "build/worktree-gandr-proof.json").read_text()),
              "integrationStatus": status, "newWorkerSeededWithAcceptedUncommittedChanges": True,
              "checks": {"oldWorkersUnchanged": True, "canonicalTemplateUnchanged": True,
                         "combinedBuildPassed": True, "newWorkerHasCombinedSource": True},
              "gandrGitInitialized": False, "listenerStarted": False,
              "cloudExecutionTested": False, "securityBoundary": False}
    write(PROOF / "report.json", report)
    print(json.dumps({"report": str(PROOF / "report.json"), "checks": report["checks"],
                      "commits": report["repositoryCommits"], "workerCommits": 0}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("prepare", "finalize"))
    args = parser.parse_args()
    prepare() if args.operation == "prepare" else finalize()
