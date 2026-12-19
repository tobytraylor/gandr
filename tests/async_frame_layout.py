#!/usr/bin/env python3
"""Concurrent invocations of the same helper retain independent saved frames."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/async-core-batch/frame-regression';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run(['scripts/gsxc','tests/fixtures/async-frames/Repeated.gsx','--async','--support','examples/async/capabilities.goose','--namespace','repeated_model','--out',str(OUT)],cwd=ROOT,check=True)
code=(ROOT/'tests/fixtures/async-frames/repeated.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks'));(OUT/'conformance.goose').write_text(code)
subprocess.run(['scripts/goose','build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'conformance')],cwd=ROOT,check=True,capture_output=True,text=True);(OUT/'native-output.txt').write_text(r.stdout);print(r.stdout,end='')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--reachable-program','--wasm-max-pages','256','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
subprocess.run(['node','tests/stream_reveal.mjs',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
