#!/usr/bin/env python3
"""Run a real Gandr application check/build/export in an isolated workspace."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, required=True)
    parser.add_argument("--about", choices=("original", "agent-a"), required=True)
    parser.add_argument("--counter", choices=("original", "agent-b"), required=True)
    parser.add_argument("--archive", type=Path,
                        help="Preserve verified outputs outside the disposable candidate workspace")
    args = parser.parse_args()
    project = Path.cwd()
    sdk = args.sdk.resolve()
    source_about = (project / "routes/about.gsx").read_text()
    source_counter = (project / "routes/counter.gsx").read_text()
    assert ("Overlay worker A" in source_about) == (args.about == "agent-a")
    assert ("Overlay worker B" in source_counter) == (args.counter == "agent-b")
    commands = []
    for operation in ("check", "build", "export"):
        command = [str(sdk / "gandr"), operation, str(project)]
        subprocess.run(command, check=True)
        commands.append(command)
    output = project / "build/gandr"
    about = output / "static/about/index.html"
    counter = output / "static/counter/index.html"
    assert about.is_file() and counter.is_file()
    assert ("Overlay worker A" in about.read_text()) == (args.about == "agent-a")
    assert ("Overlay worker B" in counter.read_text()) == (args.counter == "agent-b")
    native = output / "native"
    assert native.is_file() and native.read_bytes()[:4] == b"\x7fELF"
    wasm = sorted(p for p in output.rglob("*.wasm") if p.is_file())
    assert wasm, "expected the real interactive counter's browser Wasm"
    for path in wasm:
        assert path.read_bytes()[:8] == b"\x00asm\x01\x00\x00\x00", str(path)
    report = {
        "project": str(project),
        "about": args.about,
        "counter": args.counter,
        "commands": commands,
        "sdkManifestSha256": digest(sdk / "manifest.json"),
        "gooseHome": os.environ.get("GOOSE_HOME"),
        "artifacts": {
            str(path.relative_to(project)): digest(path)
            for path in [about, counter, native, *wasm]
        },
        "listenerStarted": False,
    }
    destination = project / "build/workspace-gandr-proof.json"
    destination.write_text(json.dumps(report, indent=2) + "\n")
    if args.archive:
        archive = args.archive.resolve()
        if archive.exists():
            raise RuntimeError(f"refusing to overwrite evidence: {archive}")
        archive.mkdir(parents=True)
        for relative in report["artifacts"]:
            target = archive / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(project / relative, target)
        shutil.copyfile(destination, archive / "report.json")
    print("GANDR_WORKSPACE_PROOF", json.dumps(report), flush=True)


if __name__ == "__main__":
    main()
