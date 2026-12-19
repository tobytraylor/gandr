#!/usr/bin/env python3
"""Native and actual Wasm proof for two independent conditional signals."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]; out=ROOT/'build/independent-branches'; out.mkdir(parents=True,exist_ok=True)
subprocess.run(['python3','examples/branch_dependencies/build_independent.py'],cwd=ROOT,check=True)
fixture=ROOT/'tests/fixtures/independent-branches/main.goose'
subprocess.run(['scripts/goose','build','--debug','-o',str(out/'conformance'),str(fixture)],cwd=ROOT,check=True)
r=subprocess.run([str(out/'conformance')],cwd=ROOT,capture_output=True,text=True);(out/'native-output.txt').write_text(r.stdout);(out/'native-error.txt').write_text(r.stderr);r.check_returncode();assert r.stdout.count('PASS ')==5
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(fixture),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
subprocess.run(['node','tests/independent_branches.mjs'],cwd=ROOT,check=True)
print('Independent conditional async native/Wasm proof passed')
