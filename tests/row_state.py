#!/usr/bin/env python3
"""Prepare one bounded runtime-collection row-state O2 client trace."""
from pathlib import Path
import hashlib, json, os, subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=Path(os.environ.get('GANDR_ROW_STATE_OUT',ROOT/'build/row-state')); GSXC=Path(os.environ.get('GANDR_GSXC',ROOT/'scripts/gsxc'))
ENV={**os.environ,'GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)}; OUT.mkdir(parents=True,exist_ok=True); GEN=OUT/'generated'
SOURCE=ROOT/'examples/reactivity/RowState.gsx'
SUPPORT=ROOT/'examples/reactivity/row-state-effects.goose'
subprocess.run([str(GSXC),str(SOURCE),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN)],cwd=ROOT,env=ENV,check=True)
manifest=json.loads((GEN/'manifest.json').read_text()); assert manifest.get('profile')=='client-collections'
(GEN/'collections_runtime.goose').write_bytes((ROOT/'packages/runtime/collections/collections_runtime.goose').read_bytes())
(OUT/'plan.json').write_text(json.dumps({'profile':manifest['profile'],'format':manifest.get('format'),'domProtocol':manifest.get('domProtocol'),'manifest':manifest},indent=2)+'\n')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; subprocess.run([str(tool/'bin/goosew'),str(GEN/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'app.wasm')],cwd=ROOT,env=ENV,check=True)
def tree(root): return {str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in root.rglob('*') if p.is_file()}
before=tree(GEN); bad=OUT/'readonly-derived.gsx'; bad.write_text(SOURCE.read_text().replace('<span>{doubled}</span>', '<span onClick={() => doubled = 9}>{doubled}</span>'))
rejected=subprocess.run([str(GSXC),str(bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['message']=='collection assignments require a writable source signal; props and derived signals are read-only'; assert diagnostic['location']['file']==str(bad); assert diagnostic['location']['line']==bad.read_text().split('doubled = 9')[0].count('\n')+1; assert tree(GEN)==before
whole_collection = OUT / 'whole-collection.gsx'
whole_source = SOURCE.read_text().replace('    return\n    <main>', '    return\n    <main><span>{users}</span>', 1)
whole_collection.write_text(whole_source)
whole = subprocess.run(
    [str(GSXC), str(whole_collection), '--collections', '--support', str(SUPPORT),
     '--namespace', 'row_state_model', '--out', str(GEN), '--diagnostics', 'json'],
    cwd=ROOT, env=ENV, text=True, capture_output=True,
)
assert whole.returncode != 0 and whole.stderr == ''
whole_diagnostic = json.loads(whole.stdout)
assert whole_diagnostic['message'] == (
    'render collection.len or scalar item fields; whole-collection expressions are not supported in this profile'
)
assert whole_diagnostic['location']['file'] == str(whole_collection)
assert whole_diagnostic['location']['line'] == whole_source[:whole_source.index('{users}')].count('\n') + 1
assert whole_diagnostic['excerpt']['text'].strip() == '<main><span>{users}</span>'
assert tree(GEN) == before
wrong_type=OUT/'callback-wrong-type.gsx'; wrong_type.write_text(SOURCE.read_text().replace('incrementBy(2)', 'incrementBy(true)'))
wrong=subprocess.run([str(GSXC),str(wrong_type),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert wrong.returncode!=0; wrong_diag=json.loads(wrong.stdout); assert 'callback argument type' in wrong_diag['message']; assert wrong_diag['location']['file']==str(wrong_type); assert tree(GEN)==before
param_write=OUT/'callback-param-write.gsx'; param_write.write_text(SOURCE.read_text().replace('fn incrementBy(amount: i64) { count += amount; }', 'fn incrementBy(amount: i64) { amount = 2; }'))
param=subprocess.run([str(GSXC),str(param_write),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert param.returncode!=0; param_diag=json.loads(param.stdout); assert 'callback parameters are read-only' in param_diag['message']; assert param_diag['location']['file']==str(param_write); assert tree(GEN)==before
prop_write=OUT/'readonly-prop.gsx'; prop_write.write_text(SOURCE.read_text().replace('<span>{doubled}</span>', '<span onClick={() => count = 9}>{doubled}</span>'))
rejected=subprocess.run([str(GSXC),str(prop_write),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['message']=='collection assignments require a writable source signal; props and derived signals are read-only'; assert diagnostic['location']['file']==str(prop_write); assert diagnostic['location']['line']==prop_write.read_text().split('count = 9')[0].count('\n')+1; assert tree(GEN)==before
prop_bad=OUT/'prop-effect-trigger.gsx'; prop_bad.write_text(SOURCE.read_text().replace('effect(doubled)', 'effect(count * 2)'))
rejected=subprocess.run([str(GSXC),str(prop_bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['message']=='row effects require a direct local scalar trigger'; assert diagnostic['location']['file']==str(prop_bad); assert tree(GEN)==before
cleanup_bad=OUT/'string-cleanup.gsx'; cleanup_bad.write_text(SOURCE.read_text().replace('unsubscribe(handle, value)', 'unsubscribe(handle, "bad")'))
rejected=subprocess.run([str(GSXC),str(cleanup_bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['message']=='row cleanup arguments support only i64 or bool'; assert diagnostic['location']['file']==str(cleanup_bad); assert tree(GEN)==before
settled_bad=OUT/'flush-on-settled.gsx'; settled_bad.write_text(SOURCE.read_text().replace('seen = setupRuns;', 'flush();'))
rejected=subprocess.run([str(GSXC),str(settled_bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['message']=='flush() is not allowed inside row onSettled setup; its writes join the current flush continuation'; assert diagnostic['location']['file']==str(settled_bad); assert tree(GEN)==before
event_cleanup_bad=OUT/'event-on-settled-cleanup.gsx'; event_cleanup_bad.write_text(SOURCE.read_text().replace('onSettled() { afterSettled = afterFlush; afterFlush += 1; }', 'onSettled() { cleanup(queued) { handle => unsubscribe(handle, handle); } afterSettled = afterFlush; afterFlush += 1; }'))
rejected=subprocess.run([str(GSXC),str(event_cleanup_bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['location']['file']==str(event_cleanup_bad); assert tree(GEN)==before
recursive_bad=OUT/'recursive-callback.gsx'; recursive_bad.write_text(SOURCE.read_text().replace('fn lifecycleTail() {', 'fn lifecycleTail() { lifecycleTail();'))
rejected=subprocess.run([str(GSXC),str(recursive_bad),'--collections','--support',str(SUPPORT),'--namespace','row_state_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=ENV,text=True,capture_output=True)
assert rejected.returncode!=0; diagnostic=json.loads(rejected.stdout); assert diagnostic['location']['file']==str(recursive_bad); assert diagnostic['location']['line']==recursive_bad.read_text().split('lifecycleTail();')[0].count('\n')+1; assert 'recursive' in diagnostic['message'].lower() or 'cycle' in diagnostic['message'].lower(); assert tree(GEN)==before
subprocess.run(['node',str(ROOT/'tests/row_state.mjs')],cwd=ROOT,env={**ENV,'GANDR_ROW_STATE_OUT':str(OUT)},check=True)
print('PASS runtime-collection row-state source/manifest, rejection preservation and O2 trace')
