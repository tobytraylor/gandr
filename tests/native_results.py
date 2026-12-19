#!/usr/bin/env python3
"""Focused generated native capability ownership/codec proof."""
from pathlib import Path
import json,subprocess,hashlib
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/native-results';FIX=ROOT/'tests/fixtures/native-results'
command=[str(ROOT/'scripts/gsxc'),str(FIX/'App.gsx'),'--root','App','--async-view','--native-host','--functions',str(FIX/'Functions.gsx'),'--server-functions',str(FIX/'Server.gsx'),'--support',str(FIX/'Support.goose'),'--support-namespace','native_result_support','--namespace','native_results','--out',str(OUT)]
subprocess.run(command,cwd=ROOT,check=True)
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'native'),str(FIX/'main.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'native')],cwd=ROOT,capture_output=True,text=True,check=True)
assert 'PASS native async records' in r.stdout
(OUT/'native-output.txt').write_text(r.stdout)
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'client.wasm')],cwd=ROOT,check=True)
client=(OUT/'native_results_browser_tasks.goose').read_text()
assert 'native_result_support' not in client and 'queryRow' not in client and 'native_values' not in client
rpc=(OUT/'native_results_rpc.goose').read_text()
assert 'native_result_support::start(f.id,tag,f.port,w.request)' in rpc
assert 'native_result_support::cancel(f.id,f.bindings[i].tag)' in rpc
registry=json.loads((OUT/'server-functions.json').read_text());assert [x['name'] for x in registry['functions']]==['loadRow']
(OUT/'checks.json').write_text(json.dumps({'status':'passed','checks':['native generated typed record encoder and decoder','owned text survives host buffer reuse','malformed record rejects without initial publication','late cancelled completion rejected','private native capabilities absent from browser task module','generated RPC uses explicit native host start/cancel','only public server functions in registry','browser delivery Wasm compiles'],'sourceSha256':hashlib.sha256((FIX/'main.goose').read_bytes()).hexdigest(),'stdout':r.stdout,'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n')
print('Native capability result proof passed')
