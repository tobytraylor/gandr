#!/usr/bin/env python3
"""Build the general typed task library conformance and browser adapter."""
from pathlib import Path
from example_profile import build_test_fixtures
import subprocess
root=Path(__file__).resolve().parents[1]
out=root/'build'; out.mkdir(exist_ok=True)
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
if build_test_fixtures():
    subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'tasks-conformance'),'packages/runtime/tasks/conformance.goose'],cwd=root,check=True)
for source,target in [('conformance',out/'tasks-conformance.wasm'),('client',root/'build/public/tasks.wasm')]:
    if source == 'conformance' and not build_test_fixtures():
        continue
    subprocess.run([str(tool/'bin/goosew'),f'packages/runtime/tasks/{source}.goose','--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(target)],cwd=root,check=True)
