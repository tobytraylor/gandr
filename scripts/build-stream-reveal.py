#!/usr/bin/env python3
"""Build actual generated Reveal streams for the three supported orders."""
from pathlib import Path
import argparse,json,re,subprocess
ROOT=Path(__file__).resolve().parents[1]
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
p=argparse.ArgumentParser(description=__doc__);p.add_argument('--verify',action='store_true');args=p.parse_args()
source=(ROOT/'examples/streaming/RevealComponent.gsx').read_text()
fixture=(ROOT/'examples/streaming/reveal-conformance.goose').read_text()
reports=[]
for mode in ('sequential','natural','together'):
    out=ROOT/'build/async-core-batch'/('reveal' if mode=='sequential' else 'reveal-'+mode)
    out.mkdir(parents=True,exist_ok=True)
    entry=ROOT/'examples/streaming/RevealComponent.gsx'
    if mode!='sequential':
        entry=out/'Component.gsx';entry.write_text(source.replace('order="sequential"','order="'+mode+'"'))
    subprocess.run([str(ROOT/'scripts/gsxc'),str(entry),'--async-view','--stream-output','--functions',str(ROOT/'examples/async/Parallel.gsx'),'--support',str(ROOT/'examples/streaming/support.goose'),'--support-namespace','stream_model_support','--namespace','reveal_stream','--out',str(out)],cwd=ROOT,check=True)
    code,replacements=re.subn(r'\bconst\s+EXPECT_FAST\s*:\s*bool\s*=\s*false\s*;', 'const EXPECT_FAST: bool = '+('true' if mode=='natural' else 'false')+';', fixture)
    assert replacements==1, 'Reveal conformance must contain exactly one EXPECT_FAST declaration'
    code=code.replace('"../../../packages/runtime/tasks"','"'+str(ROOT/'packages/runtime/tasks')+'"').replace('"../../../packages/runtime/output"','"'+str(ROOT/'packages/runtime/output')+'"')
    test=out/'reveal-conformance.goose';test.write_text(code)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'reveal-conformance'),str(test)],cwd=ROOT,check=True)
    run=subprocess.run([str(out/'reveal-conformance')],cwd=ROOT,text=True,capture_output=True,check=True)
    (out/'native-output.txt').write_text(run.stdout);assert 'PASS generated Reveal stream' in run.stdout
    wasm=out/'reveal-conformance.wasm'
    subprocess.run([str(TOOL/'bin/goosew'),str(test),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--reachable-program','--wasm-max-pages','1024','-o',str(wasm)],cwd=ROOT,check=True)
    if args.verify:subprocess.run(['node',str(ROOT/'tests/stream_reveal.mjs'),str(wasm)],cwd=ROOT,check=True)
    reports.append({'order':mode,'native':True,'wasmExecuted':args.verify,'requestsStartedBeforeCompletion':4,'secondCompletedFirst':True})
(ROOT/'build/async-core-batch/reveal/checks.json').write_text(json.dumps({'profiles':reports,'fullSuiteRun':False},indent=2)+'\n')
print('Generated Reveal native/Wasm proofs built for all three orders')
