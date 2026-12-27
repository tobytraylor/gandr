#!/usr/bin/env python3
"""Prepare one client-only async collection-row O2/browser proof."""
from pathlib import Path
import hashlib, json, os, subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=Path(os.environ.get('GANDR_ASYNC_ROWS_OUT',ROOT/'build/async-collection-rows'))
GSXC=Path(os.environ.get('GANDR_GSXC',ROOT/'scripts/gsxc'))
ENV={**os.environ,'GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)}
OUT.mkdir(parents=True,exist_ok=True); GEN=OUT/'generated'
SOURCE=ROOT/'examples/async_rows/Rows.gsx'; FUNCTIONS=ROOT/'examples/async_rows/Functions.gsx'; SUPPORT=ROOT/'examples/async_rows/capabilities.goose'
args=[str(GSXC),str(SOURCE),'--collections','--functions',str(FUNCTIONS),'--support',str(SUPPORT),'--support-namespace','row_async_support','--namespace','row_async_model','--out',str(GEN)]
subprocess.run(args,cwd=ROOT,env=ENV,check=True)
manifest=json.loads((GEN/'manifest.json').read_text()); assert manifest.get('profile')=='client-collections'
(GEN/'collections_runtime.goose').write_bytes((ROOT/'packages/runtime/collections/collections_runtime.goose').read_bytes())
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; subprocess.run([str(tool/'bin/goosew'),str(GEN/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'app.wasm')],cwd=ROOT,env=ENV,check=True)
def tree(root): return {str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
before=tree(GEN)
cases = [
    ('wrong-key-argument', SOURCE.read_text().replace('load(user.id)', 'load(user.label)'), 'async row arguments must read the keyed i64 field'),
    ('result-attribute', SOURCE.read_text().replace('<li title={user.id}>', '<li title={result}>'), 'async collection results support Loading text content, not attributes'),
    ('forwarded-result-outside-loading', 'fn Read(value: i64) { return <span>{value}</span>; }\n' + SOURCE.read_text().replace('<span>{user.label}</span>', '<Read value={result} />'), 'async collection result reads must stay inside Loading content'),
    ('invalid-refresh-target', SOURCE.read_text().replace('refresh(result)', 'refresh(user)'), 'async collection row handlers support only refresh(result)'),
]
for name, source, message in cases:
    bad = OUT / (name + '.gsx'); bad.write_text(source)
    rejected=subprocess.run([str(GSXC),str(bad),'--collections','--functions',str(FUNCTIONS),'--support',str(SUPPORT),'--support-namespace','row_async_support','--namespace','row_async_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
    assert rejected.returncode!=0 and rejected.stderr==''
    diagnostic=json.loads(rejected.stdout)
    assert diagnostic['message']==message, diagnostic
    assert diagnostic['location']['file']==str(bad) and diagnostic['location']['line']>0 and diagnostic['excerpt']
    assert tree(GEN)==before
subprocess.run(['node',str(ROOT/'tests/async_collection_rows.mjs')],cwd=ROOT,env={**ENV,'GANDR_ASYNC_ROWS_OUT':str(OUT)},check=True)
print('PASS async collection rows source/manifest, O2 client and browser trace')
