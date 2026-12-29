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
def compile_app(source, namespace, out):
    args=[str(GSXC),str(source),'--collections','--functions',str(FUNCTIONS),'--support',str(SUPPORT),'--support-namespace','row_async_support','--namespace',namespace,'--out',str(out)]
    subprocess.run(args,cwd=ROOT,env=ENV,check=True)
control=OUT/'unguarded.gsx'
control.write_text(SOURCE.read_text().replace('<Errored fallback={Failure}>\n            <Panel user={user} />\n        </Errored>','<Panel user={user} />'))
compile_app(control,'row_async_model',GEN)
manifest=json.loads((GEN/'manifest.json').read_text()); assert manifest.get('profile')=='client-collections'
CONTROL_TEXT=control.read_text()
(GEN/'collections_runtime.goose').write_bytes((ROOT/'packages/runtime/collections/collections_runtime.goose').read_bytes())
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; subprocess.run([str(tool/'bin/goosew'),str(GEN/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'app.wasm')],cwd=ROOT,env=ENV,check=True)
def tree(root): return {str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
before=tree(GEN)
cases = [
    ('typed-async-row-callback', CONTROL_TEXT.replace('signal local = 0;', 'signal local = 0; fn writeLocal(value: i64) { local = value; }').replace('local += 1;', 'writeLocal(1);'), 'typed row callbacks require synchronous collection rows'),
    ('wrong-key-argument', CONTROL_TEXT.replace('load(user.input)', 'load(user.input + 1)'), 'async row arguments must be a direct i64 field of the keyed item'),
    ('async-dependent-row-local', CONTROL_TEXT.replace('signal local = 0;', 'signal local = untrack(result);'), 'untracked async row result reads require a tracked derived memo'),
    ('onflush-async-result-read', CONTROL_TEXT.replace('onFlush() { afterFlush = local; }', 'onFlush() { afterFlush = result; }'), 'async row onFlush bodies may not read the async result'),
    ('result-attribute', CONTROL_TEXT.replace('<section>', '<section title={result}>', 1), 'async collection results support Loading text content, not attributes'),
    ('forwarded-result-outside-loading', 'fn Read(value: i64) { return <span>{value}</span>; }\n' + CONTROL_TEXT.replace('<span>{user.label}</span>', '<Read value={result} />'), 'async collection result reads must stay inside Loading content'),
    ('forwarded-async-memo-outside-loading', 'fn Read(value: i64) { return <span>{value}</span>; }\n' + CONTROL_TEXT.replace('<span>{user.label}</span>', '<Read value={weighted} />'), 'async collection result reads must stay inside Loading content'),
    ('invalid-refresh-target', CONTROL_TEXT.replace('refresh(result)', 'refresh(user)'), 'async row handlers require refresh(result) or an independent scalar assignment'),
]
for name, source, message in cases:
    bad = OUT / (name + '.gsx'); bad.write_text(source)
    rejected=subprocess.run([str(GSXC),str(bad),'--collections','--functions',str(FUNCTIONS),'--support',str(SUPPORT),'--support-namespace','row_async_support','--namespace','row_async_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
    assert rejected.returncode!=0 and rejected.stderr==''
    diagnostic=json.loads(rejected.stdout)
    assert diagnostic['message']==message, diagnostic
    assert diagnostic['location']['file']==str(bad) and diagnostic['location']['line']>0 and diagnostic['excerpt']
    assert tree(GEN)==before
guard_cases = [
    ('invalid-fallback-signature', SOURCE.read_text().replace('error: FailureInfo', 'error: i64', 1)),
    ('fallback-helper', 'fn Helper() { return <span>helper</span>; }\n' + SOURCE.read_text().replace('<p class="message">{error.message}</p>', '<Helper />')),
    ('fallback-capture', SOURCE.read_text().replace('fn Failure(error: FailureInfo, reset: fn()) {', 'fn Failure(error: FailureInfo, reset: fn()) { signal local = 0;')),
    ('fallback-reset-arity', SOURCE.read_text().replace('reset()', 'reset(1)', 1)),
]
for name, source in guard_cases:
    bad=OUT/(name+'.gsx'); bad.write_text(source)
    rejected=subprocess.run([str(GSXC),str(bad),'--collections','--functions',str(FUNCTIONS),'--support',str(SUPPORT),'--support-namespace','row_async_support','--namespace','row_async_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
    assert rejected.returncode!=0 and rejected.stderr==''
    diagnostic=json.loads(rejected.stdout)
    assert diagnostic['location']['file']==str(bad) and diagnostic['location']['line']>0 and diagnostic['excerpt']
    assert tree(GEN)==before
GUARDED=OUT/'guarded'; compile_app(SOURCE,'row_error_model',GUARDED)
(GUARDED/'collections_runtime.goose').write_bytes((ROOT/'packages/runtime/collections/collections_runtime.goose').read_bytes())
subprocess.run([str(tool/'bin/goosew'),str(GUARDED/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'guarded.wasm')],cwd=ROOT,env=ENV,check=True)
subprocess.run(['node',str(ROOT/'tests/async_collection_rows.mjs')],cwd=ROOT,env={**ENV,'GANDR_ASYNC_ROWS_OUT':str(OUT)},check=True)
print('PASS async collection rows source/manifest, O2 client and browser trace')
