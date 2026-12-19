#!/usr/bin/env python3
"""Focused generated async-read/SSR context proof; no full-suite or timing run."""
from pathlib import Path
import subprocess,json,hashlib
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/context-reads';FIX=ROOT/'tests/fixtures/context-reads'
OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),str(FIX/'App.gsx'),'--root','App','--async-view','--functions',str(FIX/'Functions.gsx'),'--server-functions',str(FIX/'Server.gsx'),'--support',str(FIX/'Support.goose'),'--namespace','context_reads','--out',str(OUT/'generated')],cwd=ROOT,check=True)
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'native'),str(FIX/'main.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'native')],cwd=ROOT,check=True,text=True,capture_output=True)
assert 'independent SSR owners retain hidden context' in r.stdout
(OUT/'native-output.txt').write_text(r.stdout)
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'generated/client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'client.wasm')],cwd=ROOT,check=True)
rpc=(OUT/'generated/context_reads_rpc.goose').read_text()
assert 'if function==3 { return true; }' in rpc
public=(OUT/'generated/context_reads_browser_tasks.goose').read_text()
assert 'RequestContext' not in public and 'context_reads_support' not in public
manifest=json.loads((OUT/'generated/server-functions.json').read_text())
assert all(fn['arguments']==['i64'] for fn in manifest['functions'])
(OUT/'checks.json').write_text(json.dumps({'status':'passed','checks':['independent native SSR owners','direct and shared wrapped suspension','zero-context SSR rejected','transitive RPC admission emitted','public-only RPC arguments','private native adapter excluded from browser','public browser Wasm compiles'],'nativeSha256':hashlib.sha256((OUT/'native').read_bytes()).hexdigest(),'stdout':r.stdout,'fullSuiteRun':False},indent=2)+'\n')
print('context reads proof passed')
