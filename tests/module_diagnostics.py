#!/usr/bin/env python3
"""Focused B287 source-located diagnostics for imported Goose restrictions."""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "build/gsxc"


def run_case(root: Path, helper: str, code: str, *, sidecar: bool = False, min_line: int = 2):
    shared = root / "shared"
    shared.mkdir(exist_ok=True)
    (shared / "helper.goose").write_text(helper)
    if sidecar:
        (shared / "helper.build").write_text('c_sources = ["helper.c"];\n')
    source = root / "App.gsx"
    source.write_text('import helper from "shared";\nfn App() { return (<p>ok</p>); }\n')
    env = {**os.environ, "GANDR_PROJECT_ROOT": str(root)}
    result = subprocess.run(
        [str(COMPILER), source, "--diagnostics", "json", "--out", root / "out"],
        text=True, capture_output=True, env=env,
    )
    assert result.returncode == 1 and result.stderr == "", result
    record = json.loads(result.stdout)
    assert record["location"]["file"].endswith("helper.goose"), record
    assert record["location"]["line"] >= min_line, record
    assert record["location"]["column"] >= 1, record
    assert record["code"] == code, record
    assert record["hint"], record
    if code == "GANDR-M004":
        line = helper.splitlines()[2]
        assert record["location"]["column"] == line.index("f64") + 1, record
    return result, record


with tempfile.TemporaryDirectory(prefix="gandr-module-diagnostics-") as name:
    root = Path(name)
    cases = [
        ("namespace helper;\nextern fn native_only() -> i64 = \"native_only\";\n", "GANDR-M013"),
        ("namespace helper;\nstruct User { name: string }\n", "GANDR-M009"),
        ("namespace helper;\nstruct User { id: i64 }\nfn load(value: f64) -> i64 { return 1; }\n", "GANDR-M004"),
        ("namespace helper;\nimport other;\nfn load() -> i64 { return 1; }\n", "GANDR-M007"),
        ("namespace wrong;\nfn load() -> i64 { return 1; }\n", "GANDR-M016", 1),
        ("namespace helper;\nvar native_value: i64 = 1;\n", "GANDR-M015"),
    ]
    for case in cases:
        helper, code = case[:2]
        run_case(root, helper, code, min_line=case[2] if len(case) > 2 else 2)
    result, record = run_case(root, "namespace helper;\nfn load() -> i64 { return 1; }\n", "GANDR-M017", sidecar=True, min_line=1)
    assert record["location"]["line"] == 1

    # Human output keeps the historical message and now includes source span
    # plus the same actionable hint.
    helper = root / "shared/helper.goose"
    helper.write_text("namespace helper;\nextern fn native_only() -> i64 = \"native_only\";\n")
    text = subprocess.run(
        [str(COMPILER), root / "App.gsx", "--out", root / "text-out"],
        text=True, capture_output=True, env={**os.environ, "GANDR_PROJECT_ROOT": str(root)},
    )
    assert text.returncode == 1 and "helper.goose:2:" in text.stderr
    assert "native-only module" in text.stderr

print("B287 imported-module diagnostics passed")
