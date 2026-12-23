#!/usr/bin/env python3
"""Stable targeted compiler/runtime runner for the async imported-helper view.

Unlike the combined proof, this keeps its source and generated output under
build/ so a compiler-only retry does not recreate the standalone fixture.
"""
from pathlib import Path
import hashlib
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "build/async-imports-view-source"
OUT = ROOT / "build/async-imports-view"
SUPPORT = ROOT / "examples/async/capabilities.goose"

def run(*args, check=True, extra_env=None):
    env = os.environ.copy()
    if extra_env:
        env.update({str(key): str(value) for key, value in extra_env.items()})
    return subprocess.run([str(value) for value in args], cwd=ROOT, env=env,
                          text=True, capture_output=True, check=check)


SOURCE.mkdir(parents=True, exist_ok=True)
for name in ("AsyncView.gsx", "Functions.gsx", "helpers.goose"):
    shutil.copy2(ROOT / "examples/async_imports" / name, SOURCE / name)
result = run(ROOT / "scripts/gsxc", SOURCE / "AsyncView.gsx", "--async-view",
             "--functions", SOURCE / "Functions.gsx", "--support", SUPPORT,
             "--support-namespace", "async_support", "--namespace",
             "async_import_model", "--out", OUT, check=False)
assert result.returncode == 0, result.stderr

wasm = OUT / "client.wasm"
result = run(TOOL / "bin/goosew", OUT / "client.goose", "--stdlib",
             TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o",
             wasm, check=False)
assert result.returncode == 0, result.stderr
env = {"GANDR_ASYNC_IMPORTS_VIEW_OUT": OUT}
native = run("python3", ROOT / "tests/async_imports_view.py", check=False,
             extra_env=env)
assert native.returncode == 0, native.stdout + native.stderr
browser = run("node", ROOT / "tests/async_imports_view.mjs", check=False,
              extra_env=env)
assert browser.returncode == 0, browser.stdout + browser.stderr
report = ROOT / "build/async-imports-report/view-evidence.json"
report.write_text(
    '{\n'
    '  "scope": "async-view imported helper stable retry",\n'
    f'  "helperSha256": "{hashlib.sha256((SOURCE / "helpers.goose").read_bytes()).hexdigest()}",\n'
    f'  "wasmSha256": "{hashlib.sha256(wasm.read_bytes()).hexdigest()}"\n'
    '}\n'
)
print("PASS stable async-view imported-helper proof")
