#!/usr/bin/env python3
"""Build the bounded two-independent-conditional async profile."""
from pathlib import Path
import subprocess
import shutil

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "build/independent-branches"
OUT.mkdir(parents=True, exist_ok=True)
(ROOT / "build/public").mkdir(parents=True, exist_ok=True)
inputs = ROOT / "build/independent-branches-input"
inputs.mkdir(parents=True, exist_ok=True)
capabilities = (ROOT / "examples/branch_dependencies/Capabilities.goose").read_text()
declaration = "namespace branch_support;"
if capabilities.count(declaration) != 1:
    raise RuntimeError("Selected-branch capability namespace declaration changed")
capability_input = inputs / "Capabilities.goose"
capability_input.write_text(capabilities.replace(declaration, "namespace branch_independent_support;"))
# Retire only the obsolete generated adapter from the earlier build recipe.
(OUT / "branch_support.goose").unlink(missing_ok=True)
subprocess.run([
    str(ROOT / "scripts/gsxc"), "examples/branch_dependencies/Independent.gsx",
    "--root", "IndependentBranches", "--async-view", "--async-timeout-ms", "5000",
    "--functions", "examples/branch_dependencies/IndependentFunctions.gsx",
    "--support", str(capability_input),
    "--support-namespace", "branch_independent_support", "--namespace", "branch_independent",
    "--out", str(OUT),
], cwd=ROOT, check=True)
template=(ROOT/'examples/branch_dependencies/page.goose.in').read_text()
replacements = [
    ('namespace branch_server;', 'namespace branch_independent_server;'),
    ('branch_model_owner', 'branch_independent_owner'),
    ('branch_model', 'branch_independent'),
    ('branch-dependencies', 'independent-branches'),
    ('This bounded proof has one static owner and one async signal.',
     'This bounded proof has one static owner and two independent conditional async signals.'),
]
for old, new in replacements:
    if old not in template:
        raise RuntimeError('Native branch adapter template changed: ' + old)
    template = template.replace(old, new)
(OUT/'branch_independent_server.goose').write_text(template)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(ROOT / "build/public/independent-branches.wasm"),
], cwd=ROOT, check=True)
shutil.copy2(ROOT / "build/public/independent-branches.wasm", OUT / "client.wasm")
