#!/usr/bin/env python3
"""Focused parser/lowering checks for the bounded B011 callback profile."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / "scripts" / "gsxc"
FIXTURE = ROOT / "examples" / "reactivity" / "examples" / "Callbacks.gsx"


def compile_source(source: str, extra=()):
    with tempfile.TemporaryDirectory(prefix="gandr-callback-") as temp:
        path = Path(temp) / "input.gsx"
        out = Path(temp) / "out"
        path.write_text(source, encoding="utf-8")
        result = subprocess.run([str(GSXC), str(path), *extra, "--out", str(out)], text=True,
                                capture_output=True, cwd=ROOT)
        artifacts = {}
        if result.returncode == 0:
            artifacts["model"] = (out / "solid_model.goose").read_text(encoding="utf-8")
            artifacts["manifest"] = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
        return result, artifacts


def main():
    result, artifacts = compile_source(FIXTURE.read_text(encoding="utf-8"))
    assert result.returncode == 0, result.stderr
    model = artifacts["model"]
    assert "callback_next0" in model
    assert "q.p0 = callback_next0" in model
    manifest = artifacts["manifest"]
    assert len(manifest["events"]) == 1

    forwarded = FIXTURE.read_text(encoding="utf-8").replace(
        "fn App() {", "fn Wrapper<onBirthday: fn(i64)>(user: User) { return (<UserRow user={user} onBirthday={onBirthday} />); }\n\nfn App() {")
    forwarded = forwarded.replace("<UserRow user={user} onBirthday={birthday} />", "<Wrapper user={user} onBirthday={birthday} />")
    result, artifacts = compile_source(forwarded)
    assert result.returncode == 0, result.stderr
    assert "callback_next0" in artifacts["model"]

    repeated = FIXTURE.read_text(encoding="utf-8").replace(
        "fn birthday(id: i64) { count += id; }", "fn birthday(id: i64) { count += id; count += id; }")
    result, artifacts = compile_source(repeated)
    assert result.returncode == 0, result.stderr
    assert "callback_next0_0" in artifacts["model"] and "callback_next0_1" in artifacts["model"]

    wrong_type = FIXTURE.read_text(encoding="utf-8").replace(
        "onBirthday={birthday}", "onBirthday={count}")
    result, _ = compile_source(wrong_type)
    assert result.returncode != 0 and "callback" in result.stderr.lower()

    missing = FIXTURE.read_text(encoding="utf-8").replace(
        "onBirthday={birthday}", "onBirthday={missing}")
    result, _ = compile_source(missing)
    assert result.returncode != 0 and "callback" in result.stderr.lower()
    result, _ = compile_source(FIXTURE.read_text(encoding="utf-8"), ("--collections", "--support", str(ROOT / "examples/reactivity/fixture.goose")))
    assert result.returncode != 0 and "callback" in result.stderr.lower()
    print("component callback checks passed")


if __name__ == "__main__":
    main()
