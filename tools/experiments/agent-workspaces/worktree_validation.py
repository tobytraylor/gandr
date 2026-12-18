#!/usr/bin/env python3
"""Check/build/export the disposable worktree sample, without starting servers."""
import argparse
import hashlib
import html
import json
import os
from pathlib import Path
import re
import subprocess


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, required=True)
    parser.add_argument("--about", choices=("original", "worker-a"), required=True)
    parser.add_argument("--counter", choices=("original", "worker-b"), required=True)
    args = parser.parse_args()
    project = Path.cwd()
    about_source = (project / "routes/about.gsx").read_text()
    counter_source = (project / "routes/counter.gsx").read_text()
    assert ("Worktree worker A" in about_source) == (args.about == "worker-a")
    assert ("signal doubled" in counter_source) == (args.counter == "worker-b")
    commands = []
    for operation in ("check", "build", "export"):
        command = [str(args.sdk.resolve() / "gandr"), operation, str(project)]
        subprocess.run(command, check=True)
        commands.append(command)
    output = project / "build/gandr"
    about = output / "static/about/index.html"
    counter = output / "static/counter/index.html"
    assert ("Worktree worker A" in about.read_text()) == (args.about == "worker-a")
    counter_text = html.unescape(re.sub(r"<[^>]*>", "", counter.read_text()))
    assert ("Doubled:" in counter_text) == (args.counter == "worker-b")
    if args.counter == "worker-b":
        assert re.search(r"Doubled:\s*0", counter_text), counter_text
        assert ">Reset</button>" in counter.read_text()
    native = output / "native"
    assert native.read_bytes()[:4] == b"\x7fELF"
    wasm = sorted(output.rglob("*.wasm"))
    assert wasm
    for path in wasm:
        assert path.read_bytes()[:8] == b"\0asm\1\0\0\0"
    report = {"project": str(project), "about": args.about, "counter": args.counter,
              "commands": commands, "sdkManifestSha256": sha(args.sdk / "manifest.json"),
              "launcherGooseHome": str(project / "build/gandr/goose-home"),
              "artifacts": {str(p.relative_to(project)): sha(p) for p in [about, counter, native, *wasm]},
              "listenerStarted": False, "browserInteractionsRun": False}
    (project / "build/worktree-gandr-proof.json").write_text(json.dumps(report, indent=2) + "\n")
    print("GANDR_WORKTREE_PROOF", json.dumps(report), flush=True)


if __name__ == "__main__":
    main()
