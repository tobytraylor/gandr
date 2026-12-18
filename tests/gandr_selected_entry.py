#!/usr/bin/env python3
"""Focused B230 proof for Goose-selected consumer entry files."""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = ROOT / "scripts/gandr"


def run(*args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(LAUNCHER), *args], cwd=ROOT, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=check,
    )


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    global LAUNCHER
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--command",type=Path,default=LAUNCHER)
    LAUNCHER=parser.parse_args().command.resolve()
    with tempfile.TemporaryDirectory(prefix="gandr selected entry ") as raw:
        project = Path(raw) / "app with spaces ' and $()"
        run("new", str(project))
        app = project / "src/App.gsx"
        main_source = project / "src/Main.gsx"
        main_source.write_bytes(app.read_bytes())
        app.unlink()
        (project / "build.goose").write_text(
            'import std;\nimport os;\n\n'
            'fn main() { var output: u8[>..] = []; '
            'format(output, "profile=resumable\\nentry=src/Main.gsx\\n"); '
            'assert(write_file_atomic("build/gandr/build-selection", output)); }\n'
        )

        selected = run("check", str(project))
        assert "src/Main.gsx" in selected.stdout, selected.stdout
        assert not (project / "build/gandr/native").exists()
        assert not (project / "build/gandr/generated/app.wasm").exists()

        run("build", str(project))
        native = project / "build/gandr/native"
        wasm = project / "build/gandr/generated/app.wasm"
        before = {
            "native": (digest(native), native.stat().st_mtime_ns),
            "wasm": (digest(wasm), wasm.stat().st_mtime_ns),
        }
        selected = run("check", str(project))
        assert "src/Main.gsx" in selected.stdout, selected.stdout
        after = {
            "native": (digest(native), native.stat().st_mtime_ns),
            "wasm": (digest(wasm), wasm.stat().st_mtime_ns),
        }
        assert before == after, (before, after)

        # Keep an otherwise-valid old App.gsx present and prove diagnostics
        # follow the selected Goose entry rather than the stale fallback.
        (project / "src/App.gsx").write_bytes(main_source.read_bytes())
        main_source.write_text("fn App() { return (<div>broken")
        failed = run("check", str(project), check=False)
        assert failed.returncode != 0
        assert "src/Main.gsx" in failed.stderr, failed.stderr
        assert digest(native) == before["native"][0]
        assert digest(wasm) == before["wasm"][0]

        default = Path(raw) / "default"
        run("new", str(default))
        checked = run("check", str(default))
        assert "src/App.gsx" in checked.stdout, checked.stdout

    print("gandr selected entry: pass ("+str(LAUNCHER)+")")


if __name__ == "__main__":
    main()
