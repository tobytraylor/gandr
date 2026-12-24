#!/usr/bin/env python3
"""Native and executed-Wasm proof for the bounded component_owners runtime."""
from pathlib import Path
import hashlib, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_DYNAMIC_TASK_CHILDREN_OUT', ROOT / 'build/dynamic-task-children'))
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / 'examples/ownership/DynamicTaskChildren.goose'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'dynamic_task_children'), str(SOURCE)], cwd=ROOT, check=True)
native = subprocess.run([str(OUT / 'dynamic_task_children')], cwd=ROOT, check=True, text=True, capture_output=True).stdout
(OUT / 'native-output.log').write_text(native)
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool / 'bin/goosew'), str(SOURCE), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(OUT / 'dynamic_task_children.wasm')], cwd=ROOT, check=True)
env = dict(os.environ, DYNAMIC_TASK_CHILDREN_WASM=str(OUT / 'dynamic_task_children.wasm'))
subprocess.run(['node', str(ROOT / 'tests/dynamic_task_children.mjs')], cwd=ROOT, env=env, check=True)
(OUT / 'qualification.json').write_text(json.dumps({
    'sourceSha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
    'native': True, 'executedWasm': True, 'fullSuiteRun': False,
    'scope': 'bounded component_owners proof; no GSX For, DOM bridge, dynamic factories or region-slot recycling claim'
}, indent=2) + '\n')
print('PASS native and executed-Wasm dynamic task-child ownership proof')
