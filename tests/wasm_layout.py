#!/usr/bin/env python3
"""Small native/Wasm fixed-layout check, independent of the retired demo server."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/wasm-layout';OUT.mkdir(parents=True,exist_ok=True)
SOURCE=ROOT/'tests/fixtures/wasm-layout'
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'native'),str(SOURCE/'resume-fixture.goose')],cwd=ROOT,check=True)
subprocess.run([str(OUT/'native'),'write',str(OUT/'image.bin')],cwd=ROOT,check=True)
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(SOURCE/'resume.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'probe.wasm')],cwd=ROOT,check=True)
subprocess.run(['node',str(ROOT/'tests/wasm_layout.mjs')],cwd=ROOT,check=True)
result=subprocess.check_output([str(OUT/'native'),'verify',str(OUT/'large.bin')],cwd=ROOT,text=True)
assert '"count":9007199254740994' in result
print('PASS native verifies exact Wasm 64-bit image')
