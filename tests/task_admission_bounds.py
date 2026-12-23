#!/usr/bin/env python3
"""Native/Wasm proof for bounded, acyclic task admission semantics."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build' / 'task-admission-bounds'
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, 'GANDR_REPO_ROOT': str(ROOT), 'GANDR_PROJECT_ROOT': str(ROOT)}
source = ROOT / 'tests' / 'task_admission_bounds.goose'
native = OUT / 'conformance'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(source)], cwd=ROOT, env=env, check=True)
native_run = subprocess.run([str(native)], cwd=ROOT, env=env, text=True, capture_output=True, check=True)
expected = (
    'PASS 31-level acyclic join chain settles in order\n'
    'PASS reverse-slot 31-level join chain propagates at full depth\n'
    'PASS task admission capacity is structured and disposal cleans work\n'
    'PASS stale generations, foreign owners and unrelated progress are isolated\n'
)
assert native_run.stdout == expected, native_run.stdout + native_run.stderr

tool = ROOT / '.tools' / 'goose-to-wasm-v2026.6-10-linux-x64'
wasm = OUT / 'conformance.wasm'
subprocess.run([str(tool / 'bin/goosew'), str(source), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(wasm)], cwd=ROOT, env=env, check=True)
subprocess.run(['node', str(ROOT / 'tests/task_admission_bounds.mjs')], cwd=ROOT, env=env, check=True)
print('PASS task admission bounds native/Wasm proof')
