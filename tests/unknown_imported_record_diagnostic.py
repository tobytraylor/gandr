#!/usr/bin/env python3
"""B084 actionable diagnostics for unknown imported record constructors."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"

def run(source, out):
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))
    return subprocess.run([str(COMPILER), str(source), "--namespace", "unknown_record_diagnostic",
                           "--diagnostics", "json", "--out", str(out)],
                          cwd=ROOT, env=env, text=True, capture_output=True)

with tempfile.TemporaryDirectory(prefix="gandr-unknown-imported-record-", dir=ROOT / "build") as raw:
    root = Path(raw); helper_dir = root / "helpers"; helper_dir.mkdir()
    (helper_dir / "helpers.goose").write_text(
        "namespace helpers;\r\n\r\nstruct Profile { count: i64, label: u8[..16] }\r\n"
    )
    source = root / "App.gsx"
    source.write_text(
        'import helpers from "helpers";\r\n'
        'fn App() {\r\n'
        '    let prefix = "π 🪿"; let value = helpers::Profile { count: 1, label: prefix };\r\n'
        '    return <p>{value.count}</p>;\r\n}\r\n'
    )
    out = root / "out"
    valid = run(source, out)
    assert valid.returncode == 0, valid.stdout + valid.stderr
    before = {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()}

    source.write_text(
        'import helpers from "helpers";\r\n'
        'fn App() {\r\n'
        '    let prefix = "π 🪿"; let value = helpers::Missing { count: 1, label: prefix };\r\n'
        '    return <p>{value.count}</p>;\r\n}\r\n'
    )
    rejected = run(source, out)
    assert rejected.returncode != 0 and rejected.stderr == "", rejected.stderr
    diagnostic = json.loads(rejected.stdout)
    assert diagnostic["code"] == "GANDR-M004", diagnostic
    assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M004.md"}, diagnostic
    assert diagnostic["message"] == "unknown imported record type: helpers::Missing", diagnostic
    assert "defining Goose module" in diagnostic["hint"] and "declared name" in diagnostic["hint"], diagnostic
    line = source.read_text().splitlines()[2]
    assert diagnostic["location"] == {
        "file": str(source), "line": 3, "column": line.index("Missing") + 1,
        "columnUnit": "unicode-codepoint",
    }, diagnostic
    assert diagnostic["excerpt"] == {"text": line, "caretColumn": line.index("Missing") + 1, "columnUnit": "unicode-codepoint"}, diagnostic
    after = {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()}
    assert after == before, "failed diagnostic changed previously generated output"

    source.write_text(
        'fn App() {\r\n'
        '    let value = other::Missing { count: 1, label: "x" };\r\n'
        '    return <p>{value.count}</p>;\r\n}\r\n'
    )
    no_alias = run(source, out)
    assert no_alias.returncode != 0 and no_alias.stderr == "", no_alias.stderr
    no_alias_diagnostic = json.loads(no_alias.stdout)
    assert no_alias_diagnostic["code"] == "GANDR-M004", no_alias_diagnostic
    assert no_alias_diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M004.md"}, no_alias_diagnostic
    assert no_alias_diagnostic["message"] == "unknown imported record type: other::Missing", no_alias_diagnostic
    assert {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()} == before

    authored = ROOT / "examples/tooling/lsp/UnknownRecord.gsx"
    authored_bad = run(authored, out)
    assert authored_bad.returncode != 0 and not authored_bad.stderr, authored_bad.stdout + authored_bad.stderr
    authored_diagnostic = json.loads(authored_bad.stdout)
    assert authored_diagnostic["code"] == "GANDR-M004" and authored_diagnostic["message"] == "unknown imported record type: helpers::Missing", authored_diagnostic
    assert authored_diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M004.md"}, authored_diagnostic
    assert authored_diagnostic["location"]["file"] == str(authored), authored_diagnostic
    assert {p.relative_to(out): p.read_bytes() for p in out.rglob("*") if p.is_file()} == before
    repaired = run(ROOT / "examples/tooling/lsp/Records.gsx", root / "authored-repair-out")
    assert repaired.returncode == 0, repaired.stdout + repaired.stderr

print("PASS unknown imported record diagnostics preserve valid output and source locations")
