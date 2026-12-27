#!/usr/bin/env python3
"""Create editable projects from the existing Learn inventory, without execution."""
from pathlib import Path
import copy
import hashlib
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/new-from-example"
OUT.mkdir(parents=True, exist_ok=True)
CLI = Path(os.environ.get("GANDR_NEW_FROM_CLI", ROOT / "scripts/gandr"))
BINARY = Path(os.environ.get("GANDR_NEW_FROM_BINARY", ROOT / "build/gandr"))
SOURCE = ROOT / "examples/01-getting-started/06-counter"


def inventory(path):
    return {str(p.relative_to(path)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in path.rglob("*") if p.is_file()}


with tempfile.TemporaryDirectory(prefix="projects-", dir=OUT) as raw:
    work = Path(raw)
    source = work / "source"
    shutil.copytree(SOURCE, source, ignore=shutil.ignore_patterns("build"))
    (source / "build").mkdir()
    (source / "build/private-cache").write_text("do not copy")
    (source / "unlisted.txt").write_text("not in the working inventory")
    (source / "LICENSE").write_bytes((ROOT / "LICENSE").read_bytes())
    destination = work / "app with 'quotes' $(touch injected)"
    result = subprocess.run([str(CLI), "new", str(destination), "--from", str(source)],
                            cwd=ROOT, text=True, capture_output=True, timeout=120)
    assert result.returncode == 0, result.stdout + result.stderr
    original = json.loads((source / ".learn-project.json").read_text())
    expected = {row["path"]: row["sha256"] for row in original["workingFiles"]}
    expected[".learn-project.json"] = hashlib.sha256((source / ".learn-project.json").read_bytes()).hexdigest()
    expected["LICENSE"] = hashlib.sha256((source / "LICENSE").read_bytes()).hexdigest()
    assert inventory(destination) == expected
    assert not (ROOT / "injected").exists()
    assert (destination / ".gandr-version").read_bytes() == (source / ".gandr-version").read_bytes()

    # Remaining preflight cases use the already prepared binary. No package
    # manager, build entry, Python or Node is available to this copy operation.
    tools = work / "tools"
    tools.mkdir()
    (tools / "chmod").symlink_to(shutil.which("chmod"))
    env = dict(os.environ, PATH=str(tools), GANDR_SDK_VERSION="0.9.0-do-not-repin")

    def create(src, dest):
        return subprocess.run([str(BINARY), "new-from"], cwd=ROOT, text=True,
                              capture_output=True, timeout=15,
                              env=dict(env, GANDR_NEW_SOURCE=str(src), GANDR_NEW_PATH=str(dest)))

    for name, mutate, needle in [
        ("changed", lambda s, m: (s / m["workingFiles"][-1]["path"]).write_text("changed"), "differs from its prepared inventory"),
        ("unsafe", lambda s, m: m["workingFiles"][0].update(path="../outside"), "unsafe path"),
        ("duplicate", lambda s, m: m["workingFiles"].append(copy.deepcopy(m["workingFiles"][0])), "duplicate or overlapping"),
        ("overlap", lambda s, m: m["workingFiles"].append(dict(m["workingFiles"][0], path="src")), "duplicate or overlapping"),
        ("missing-pin", lambda s, m: m.update(workingFiles=[r for r in m["workingFiles"] if r["path"] != ".gandr-version"]), "missing its SDK pin"),
        ("wrong-pin", lambda s, m: m.update(sdkVersion="0.9.0"), "SDK pin differs"),
        ("invalid-version", lambda s, m: m.update(sdkVersion="0.1.0\nnot-a-version"), "invalid example SDK version"),
        ("symlink", lambda s, m: ((s / "README.md").unlink(), (s / "README.md").symlink_to(source / "README.md")), "symlinks"),
        ("missing-file", lambda s, m: (s / "README.md").unlink(), "missing or not regular"),
    ]:
        case = work / name
        shutil.copytree(source, case)
        metadata = copy.deepcopy(original)
        mutate(case, metadata)
        (case / ".learn-project.json").write_text(json.dumps(metadata))
        target = work / (name + "-out")
        failed = create(case, target)
        assert failed.returncode == 1 and needle in failed.stderr, (name, failed.stdout, failed.stderr)
        assert not target.exists(), f"{name} wrote a project before rejecting its source"

    before = inventory(destination)
    failed = create(source, destination)
    assert failed.returncode == 1 and "existing work is retained" in failed.stderr, failed.stderr
    assert inventory(destination) == before
    linked = work / "linked"
    linked.symlink_to(work / "outside", target_is_directory=True)
    failed = create(source, linked)
    assert failed.returncode == 1 and "symlinks" in failed.stderr
    assert not (work / "outside").exists()

    for relative, kind in [("01-doc-goose-basics", "native-goose"), ("09-async-functions", "source-only")]:
        sample = ROOT / "examples/01-getting-started" / relative
        target = work / kind
        result = create(sample, target)
        assert result.returncode == 0 and kind in result.stdout, result.stdout + result.stderr
        assert (target / ".gandr-version").read_bytes() == (sample / ".gandr-version").read_bytes()
        if kind == "native-goose":
            assert os.access(target / "run.sh", os.X_OK)
        else:
            assert "source bundle" in result.stdout and "gandr dev" not in result.stdout

    for arguments in [("new", "target", "--from", "src", "--template", "minimal"),
                      ("build", "--from", "src"),
                      ("new", "target", "--from", "src", "--from", "other")]:
        rejected = subprocess.run([str(BINARY), "--parse-cli", *arguments], cwd=ROOT, capture_output=True)
        assert rejected.returncode == 2, (arguments, rejected.stderr)

(OUT / "report.json").write_text(json.dumps({"status": "passed", "classes": ["gandr-project", "native-goose", "source-only"],
    "pinPreserved": True, "inventoryOnly": True, "overwriteRefused": True, "buildExecuted": False}, indent=2) + "\n")
print("PASS prepared-example creation, exact sources/pins, execution labels and no-write rejection")
