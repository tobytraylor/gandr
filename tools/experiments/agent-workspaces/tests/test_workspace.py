#!/usr/bin/env python3
"""Focused real OverlayFS checks for the contributor workspace prototype."""
import json, os, shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
TOOL = ROOT / "tools/experiments/agent-workspaces/workspace.py"

def run(*args, check=True):
    p = subprocess.run([sys.executable, str(TOOL), *map(str, args)], text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if check and p.returncode:
        raise AssertionError(f"{args}\nstdout={p.stdout}\nstderr={p.stderr}")
    return p

def obj(*args): return json.loads(run(*args).stdout)
def main():
    with tempfile.TemporaryDirectory(prefix="gandr-workspace-") as td:
        t = Path(td); source=t/"source"; state=t/"state"; source.mkdir()
        (source/"common.txt").write_text("common\n")
        (source/"shared.txt").write_text("base\n")
        (source/"remove.txt").write_text("gone\n")
        obj("init", "--source", source, "--state", state)
        obj("create", "--state", state, "--worker", "a")
        obj("create", "--state", state, "--worker", "b")
        # Both commands run in real private user+mount namespaces.  Their
        # outputs are separate, and copy-up never changes the baseline.
        run("exec", "--state", state, "--worker", "a", "--", "sh", "-c",
            "printf A > routes-a.txt; printf out-a > build/a.txt; rm remove.txt")
        run("exec", "--state", state, "--worker", "b", "--", "sh", "-c",
            "printf B > routes-b.txt; printf out-b > build/b.txt")
        obj("create", "--state", state, "--worker", "old")
        pa=obj("propose", "--state", state, "--worker", "a"); pb=obj("propose", "--state", state, "--worker", "b")
        assert {x["path"] for x in pa["changes"]} == {"routes-a.txt", "remove.txt"}
        assert {x["path"] for x in pb["changes"]} == {"routes-b.txt"}
        assert (source/"remove.txt").read_text() == "gone\n"
        # A no-op validator succeeds and promotes both non-overlapping deltas.
        run("integrate", "--state", state, "--proposal", pa["id"], "--proposal", pb["id"], "--", "true")
        current=obj("status", "--state", state)["current"]
        assert (state/"versions"/current/"routes-a.txt").read_text() == "A"
        assert not (state/"versions"/current/"remove.txt").exists()
        # A proposal with no source delta must not delete/recreate the current
        # candidate tree when its content hash happens to be unchanged.
        obj("create", "--state", state, "--worker", "noop", "--base", current)
        pn=obj("propose", "--state", state, "--worker", "noop")
        no_op=run("integrate", "--state", state, "--proposal", pn["id"], "--", "true")
        assert json.loads(no_op.stdout)["noop"] is True
        assert obj("status", "--state", state)["current"] == current
        # A worker pinned before promotion continues to see its old baseline.
        run("exec", "--state", state, "--worker", "old", "--", "sh", "-c", "test ! -e routes-a.txt")
        # A stale proposal for the same path is rejected without promotion.
        obj("create", "--state", state, "--worker", "c")
        run("exec", "--state", state, "--worker", "c", "--", "sh", "-c", "printf C > shared.txt")
        pc=obj("propose", "--state", state, "--worker", "c")
        obj("create", "--state", state, "--worker", "d")
        run("exec", "--state", state, "--worker", "d", "--", "sh", "-c", "printf D > shared.txt")
        pd=obj("propose", "--state", state, "--worker", "d")
        before=obj("status", "--state", state)["current"]
        run("integrate", "--state", state, "--proposal", pc["id"], "--", "true")
        failed=run("integrate", "--state", state, "--proposal", pd["id"], "--", "true", check=False)
        assert failed.returncode and obj("status", "--state", state)["current"] != before
        # Validation failure, unlike a stale conflict, leaves the current
        # pointer untouched and does not publish a candidate.
        obj("create", "--state", state, "--worker", "failed")
        run("exec", "--state", state, "--worker", "failed", "--", "sh", "-c", "printf X > validation.txt")
        pf=obj("propose", "--state", state, "--worker", "failed")
        stable=obj("status", "--state", state)["current"]
        rejected=run("integrate", "--state", state, "--proposal", pf["id"], "--", "sh", "-c", "exit 7", check=False)
        assert rejected.returncode and obj("status", "--state", state)["current"] == stable
    print("agent workspace overlay checks passed")

if __name__ == "__main__": main()
