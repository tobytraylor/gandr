#!/usr/bin/env python3
"""Focused compile/rejection and executed O2 collection flush-scope trace."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=Path(os.environ.get('GANDR_COLLECTION_FLUSH_OUT',ROOT/'build/b002-collection-scopes'))
OUT.mkdir(parents=True,exist_ok=True)
SOURCE=ROOT/'examples/reactivity/CollectionFlushScopes.gsx'; GEN=OUT/'generated'
ENV={**os.environ,'GANDR_REPO_ROOT':str(ROOT),'GANDR_PROJECT_ROOT':str(ROOT)}
subprocess.run([str(ROOT/'scripts/gsxc'),str(SOURCE),'--collections','--namespace','collection_flush_scopes_model','--out',str(GEN)],cwd=ROOT,env=ENV,check=True)
assert json.loads((GEN/'manifest.json').read_text())['profile']=='client-collections'
shutil.copyfile(ROOT/'packages/runtime/collections/collections_runtime.goose', GEN/'collections_runtime.goose')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(GEN/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'app.wasm')],cwd=ROOT,env=ENV,check=True)
subprocess.run(['node',str(ROOT/'tests/collection_flush_scopes.mjs')],cwd=ROOT,env={**ENV,'GANDR_COLLECTION_FLUSH_OUT':str(OUT)},check=True)
def tree():return {str(p.relative_to(GEN)):hashlib.sha256(p.read_bytes()).hexdigest() for p in GEN.rglob('*') if p.is_file()}
before=tree()
for name,target,result,message in [('target','users','1','collection flush result target must be a writable scalar signal'),('type','number','flag','collection flush result expression type does not match its target signal')]:
    bad=OUT/f'invalid-{name}.gsx'
    bad.write_text('struct User { id:i64 }\nfn key(user:User)->i64{return user.id;}\nfn App() { signal users:User[>..]=[]; signal number=0; signal flag=false; return <main><button onClick={() => '+target+' = flush() { '+result+'; }}>bad</button><For each={users} keyed={key}>{user => <span>{user.id}</span>}</For></main>; }\n')
    rejected=subprocess.run([str(ROOT/'build/gsxc'),str(bad),'--collections','--namespace','collection_flush_scopes_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
    assert rejected.returncode!=0
    diagnostic=json.loads(rejected.stdout);assert diagnostic['message']==message
    assert diagnostic['location']['file']==str(bad) and diagnostic['location']['line']==3
    assert diagnostic['excerpt'] and tree()==before
print('PASS collection flush scopes source diagnostics and O2 Wasm execution')
