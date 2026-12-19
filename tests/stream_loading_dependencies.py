#!/usr/bin/env python3
"""A Loading boundary keeps both values pending until all its inputs are ready."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/async-core-batch/loading-values';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run(['scripts/gsxc','tests/fixtures/streaming/MultipleValues.gsx','--async-view','--stream-output','--functions','examples/async/Parallel.gsx','--support','examples/streaming/support.goose','--support-namespace','stream_model_support','--namespace','boundary_values','--out',str(OUT)],cwd=ROOT,check=True)
code=(ROOT/'tests/fixtures/streaming/multiple-values.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__OUTPUT__',str(ROOT/'packages/runtime/output'))
(OUT/'conformance.goose').write_text(code)
subprocess.run(['scripts/goose','build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'conformance')],cwd=ROOT,check=True,capture_output=True,text=True);(OUT/'native-output.txt').write_text(r.stdout);print(r.stdout,end='')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--reachable-program','--wasm-max-pages','1024','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
subprocess.run(['node','tests/stream_reveal.mjs',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
