#!/usr/bin/env python3
"""Native build-unit partition invariants without compilation or listener side effects."""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/native-unit-planner"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "tools/native_units/native_units.goose"
fixture = ROOT / "tests/fixtures/native_units/conformance.goose"
commands = [
    ("compile", [str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(fixture)]),
    ("run", [str(OUT / "conformance")]),
]
for name, command in commands:
    with (OUT / f"{name}.log").open("w") as log:
        subprocess.run(command, cwd=ROOT, check=True, stdout=log, stderr=subprocess.STDOUT)
report = {
    "status": "passed",
    "checks": ["maximum four routes", "every route appears once", "input-order independence",
               "insertion changes only its prefix bucket", "incompatible groups stay separate",
               "ineligible and requested singleton fallback", "deep common prefixes", "empty inputs"],
    "sourceSha256": hashlib.sha256(source.read_bytes()).hexdigest(),
    "fixtureSha256": hashlib.sha256(fixture.read_bytes()).hexdigest(),
    "scope": "pure native partition planner; no grouped compilation or performance claim",
}
(OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")
print((OUT / "run.log").read_text(), end="")
