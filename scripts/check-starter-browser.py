#!/usr/bin/env python3
"""Build a fresh external starter and run its real browser receipt harness."""
from pathlib import Path
import os
import subprocess
import tempfile
import sys

ROOT = Path(__file__).resolve().parents[1]
CLI = Path(os.environ.get("GANDR_STARTER_TOOL", ROOT / "scripts/gandr")).resolve()
HARNESS = ROOT / "tests" / "starter-browser.mjs"


def run(*args, cwd=None):
    result = subprocess.run([str(x) for x in args], cwd=cwd or ROOT,
                            text=True, capture_output=True)
    if result.stdout:
        print(result.stdout, end="")
    if result.stderr:
        print(result.stderr, end="", file=sys.stderr)
    if result.returncode:
        raise SystemExit(result.returncode)
    return result


def main():
    # Keep the path distinct from the checkout: this verifies the supported
    # external-project path and avoids accidentally consuming checkout outputs.
    with tempfile.TemporaryDirectory(prefix="gandr starter browser ") as scratch:
        project = Path(scratch) / "starter app"
        run(CLI, "new", project, cwd="/tmp")
        run(CLI, "build", project, cwd="/tmp")
        run("node", HARNESS, project, cwd=ROOT)
    print("starter browser checks passed")


if __name__ == "__main__":
    main()
