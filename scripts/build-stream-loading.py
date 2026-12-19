#!/usr/bin/env python3
"""Build the focused compiler-generated Loading/stream boundary proof."""
from pathlib import Path
import shutil, subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async-core-batch/loading'
OUT.mkdir(parents=True,exist_ok=True)
support=OUT/'loading-capabilities.input.goose'
support.write_text((ROOT/'examples/streaming/support.goose').read_text().replace('namespace stream_model_support;','namespace loading_stream_support;',1))
subprocess.run([
    str(ROOT/'scripts/gsxc'),str(ROOT/'examples/streaming/LoadingComponent.gsx'),
    '--async-view','--stream-output','--functions',str(ROOT/'examples/async/Parallel.gsx'),
    '--support',str(support),
    '--support-namespace','loading_stream_support','--namespace','loading_stream','--out',str(OUT)
],cwd=ROOT,check=True)
(OUT/'stream_model_support.goose').unlink(missing_ok=True)
artifact=OUT/'loading_stream_stream.goose'
text=artifact.read_text()
assert 'r::set_fallback' in text and '<p>Loading…</p>' in text
conformance=OUT/'loading-conformance.goose'
shutil.copy2(ROOT/'examples/streaming/loading-conformance.goose',conformance)
subprocess.run([
    str(ROOT/'scripts/goose'),'build','--debug','--stdlib',str(ROOT/'.tools/goose-v2026.6-linux-x64/stdlib'),
    '-o',str(OUT/'loading-conformance'),str(conformance)
],cwd=OUT,check=True)
run=subprocess.run([str(OUT/'loading-conformance')],cwd=OUT,text=True,stdout=subprocess.PIPE,check=True)
assert 'PASS Loading fallback precedes late stream completion' in run.stdout,run.stdout
print('Generated Loading boundary stream proof passed')
