#!/usr/bin/env python3
"""Focused proof for the Goose-owned consumer build-plan command.

This is contributor-side orchestration only; the command under test is the
compiled Goose developer tool and does not invoke Python for plan generation.
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def run(*args: str, env: dict[str, str] | None = None) -> str:
    result = subprocess.run(
        args,
        cwd=ROOT,
        env=env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    return result.stdout


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-consumer-plan-") as tmp:
        project = Path(tmp) / "app"
        run(str(ROOT / "scripts/gandr"), "new", str(project))
        assert (project / "build.goose").is_file()
        output = run(str(ROOT / "scripts/gandr"), "plan", str(project))
        lines = output.splitlines()
        assert lines[:2] == ["version=1", "profile=resumable"]
        assert any(line.startswith("stage=validate ") for line in lines)
        assert any(line.startswith("stage=gsx ") for line in lines)
        assert any(line.startswith("stage=wasm ") for line in lines)
        assert any(line.startswith("stage=native ") for line in lines)
        entry_hash = hashlib.sha256((project / "src/App.gsx").read_bytes()).hexdigest()
        assert f"entry_sha256={entry_hash}" in lines

        config = project / "gandr.json"
        assert not config.exists(), "new projects use executable Goose configuration"
        # An authoritative Goose entry ignores obsolete sidecar contents.
        config.write_text('{"profile":"unknown"}')
        assert run(str(ROOT / "scripts/gandr"), "plan", str(project)) == output
        build = project / "build.goose"
        build.write_text(build.read_text().replace('"resumable"', '"unknown"'))
        failed = subprocess.run(
            [str(ROOT / "scripts/gandr"), "plan", str(project)], cwd=ROOT,
            env=os.environ.copy(), text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        )
        assert failed.returncode != 0
        assert "must select resumable or filesystem-site" in failed.stderr
    print("consumer plan: pass")


if __name__ == "__main__":
    main()
