#!/usr/bin/env python3
"""Verify the actual bad/correct source fences shipped in diagnostic guides."""
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
GOOSE = ROOT / "scripts" / "goose"
GUIDES = ROOT / "docs" / "diagnostics"
OUT = ROOT / "build" / "six-worker" / "diagnostics" / "guides"
OUT.mkdir(parents=True, exist_ok=True)

FENCE = re.compile(r"```gsx\s+(\{[^\n]+\})\n(.*?)^```", re.MULTILINE | re.DOTALL)
codes = {
    "GSX001": GUIDES / "GSX001.md",
    "GSX002": GUIDES / "GSX002.md",
    "GANDR-R001": GUIDES / "GANDR-R001.md",
    "GANDR-R002": GUIDES / "GANDR-R002.md",
    "GANDR-R003": GUIDES / "GANDR-R003.md",
}


def compiler(source: str, directory: Path):
    input_path = directory / "input.gsx"
    input_path.write_text(source, encoding="utf-8")
    result = subprocess.run(
        [str(COMPILER), str(input_path), "--diagnostics", "json", "--out", str(directory / "out"), "--namespace", "diag_model"],
        text=True,
        capture_output=True,
        env={**os.environ, "GANDR_PROJECT_ROOT": str(ROOT)},
    )
    return result, input_path


def native_check(directory: Path):
    generated = directory / "out" / "diag_model.goose"
    assert generated.is_file(), sorted(p.name for p in (directory / "out").glob("*"))
    shutil.copy2(generated, directory / "diag_model.goose")
    fixture = directory / "fixture.goose"
    fixture.write_text(
        "import std;\nimport os;\nimport diag_model;\n"
        "fn main() { var state = diag_model::initial(); "
        "var html: u8[>..] = []; diag_model::html(html, state); write_stdout(html); }\n",
        encoding="utf-8",
    )
    native = directory / "native"
    built = subprocess.run(
        [str(GOOSE), "build", "--debug", "-o", str(native), str(fixture)],
        text=True,
        capture_output=True,
    )
    assert built.returncode == 0, built.stderr
    executed = subprocess.run([str(native)], text=True, capture_output=True)
    assert executed.returncode == 0, executed.stderr


for code, guide in codes.items():
    matches = [
        (json.loads(info), body)
        for info, body in FENCE.findall(guide.read_text(encoding="utf-8"))
    ]
    assert len(matches) == 2, (code, [item[0] for item in matches])
    modes = {info["mode"] for info, _ in matches}
    assert modes == {"reject", "compile"}, (code, modes)
    for info, _ in matches:
        assert info["id"].startswith("diagnostic-")
    bad_info, bad = next((info, body) for info, body in matches if info["mode"] == "reject")
    good_info, good = next((info, body) for info, body in matches if info["mode"] == "compile")
    assert bad_info["diagnostic"]

    bad_dir = Path(tempfile.mkdtemp(prefix=code + "-bad-", dir=OUT))
    rejected, _ = compiler(bad, bad_dir)
    assert rejected.returncode == 1, rejected.stderr
    record = json.loads(rejected.stdout)
    assert record["code"] == code, (code, record)
    assert good_info["mode"] == "compile"

    good_dir = Path(tempfile.mkdtemp(prefix=code + "-correct-", dir=OUT))
    accepted, _ = compiler(good, good_dir)
    assert accepted.returncode == 0, accepted.stderr
    assert accepted.stdout == ""
    native_check(good_dir)

print("B308 diagnostic guide checks passed")
