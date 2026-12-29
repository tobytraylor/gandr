#!/usr/bin/env python3
"""Focused B013 runtime collection selected record/scalar projection proof."""
from pathlib import Path
import json, os, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=Path(os.environ.get('GANDR_SELECTED_COLLECTION_OUT',ROOT/'build/selected-projection')).resolve()
GSXC=Path(os.environ.get('GANDR_GSXC',ROOT/'scripts/gsxc'))
GEN=OUT/'generated'; OUT.mkdir(parents=True,exist_ok=True)
env={**os.environ,'GANDR_REPO_ROOT':str(ROOT),'GANDR_PROJECT_ROOT':str(ROOT)}
def snapshot(): return {str(p.relative_to(GEN)):p.read_bytes() for p in GEN.rglob('*') if p.is_file()}
def expect_rejection(label, source_text, needle, code=None):
    assert source_text != (ROOT/'examples/reactivity/CollectionSelectedProjection.gsx').read_text(), label
    case=OUT/'negative'/label; case.mkdir(parents=True,exist_ok=True)
    source=case/'input.gsx'; source.write_text(source_text)
    before=snapshot()
    result=subprocess.run([str(GSXC),str(source),'--collections','--support',str(ROOT/'examples/reactivity/collection-selected-projection-support.goose'),'--namespace','selected_projection_model','--out',str(GEN),'--diagnostics','json'],cwd=ROOT,env=env,text=True,capture_output=True)
    assert result.returncode != 0, label
    diagnostic=json.loads(result.stdout)
    assert needle in diagnostic['message'], (label,diagnostic)
    if code: assert diagnostic['code']==code, diagnostic
    assert Path(diagnostic['location']['file']).resolve()==source.resolve() and diagnostic['location']['line']>0 and diagnostic['excerpt'], diagnostic
    assert snapshot()==before
subprocess.run([str(GSXC),str(ROOT/'examples/reactivity/CollectionSelectedProjection.gsx'),'--collections','--support',str(ROOT/'examples/reactivity/collection-selected-projection-support.goose'),'--namespace','selected_projection_model','--out',str(GEN)],cwd=ROOT,env=env,check=True)
if 'GANDR_GSXC' not in os.environ:
    GSXC=ROOT/'build/gsxc'
assert json.loads((GEN/'manifest.json').read_text())['profile']=='client-collections'
shutil.copy2(ROOT/'packages/runtime/collections/collections_runtime.goose',GEN/'collections_runtime.goose')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(GEN/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(OUT/'app.wasm')],cwd=ROOT,env=env,check=True)
subprocess.run(['node',str(ROOT/'tests/collection_selected_projection.mjs')],cwd=ROOT,env={**env,'GANDR_SELECTED_COLLECTION_OUT':str(OUT)},check=True)
empty=OUT/'empty'; empty.mkdir(exist_ok=True)
empty_source=empty/'CollectionSelectedProjectionEmpty.gsx'
empty_support=empty/'support.goose'
empty_source.write_text((ROOT/'examples/reactivity/CollectionSelectedProjection.gsx').read_text().replace('loadUsers()', 'loadUsersEmpty()'))
empty_support.write_text((ROOT/'examples/reactivity/collection-selected-projection-support.goose').read_text()+'\nfn loadUsersEmpty() -> User[>..] { return []; }\n')
empty_gen=empty/'generated'; empty_gen.mkdir(exist_ok=True)
subprocess.run([str(GSXC),str(empty_source),'--collections','--support',str(empty_support),'--namespace','selected_projection_empty_model','--out',str(empty_gen)],cwd=ROOT,env=env,check=True)
shutil.copy2(ROOT/'packages/runtime/collections/collections_runtime.goose',empty_gen/'collections_runtime.goose')
subprocess.run([str(tool/'bin/goosew'),str(empty_gen/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','-o',str(empty/'app.wasm')],cwd=ROOT,env=env,check=True)
subprocess.run(['node',str(ROOT/'tests/collection_selected_projection.mjs')],cwd=ROOT,env={**env,'GANDR_SELECTED_COLLECTION_EMPTY_OUT':str(empty)},check=True)
base_source=(ROOT/'examples/reactivity/CollectionSelectedProjection.gsx').read_text()
expect_rejection('annotation',base_source.replace('signal selectedId = selectedUser.id;', 'signal selectedId: bool = selectedUser.id;'),'selected projection annotation')
expect_rejection('text-annotation',base_source.replace('selectedName: string','selectedName: bool'),'selected projection annotation')
expect_rejection('source-annotation',base_source.replace('signal selectedIndex = 0;','signal selectedIndex: bool = 0;'),'collection source annotation')
expect_rejection('scalar-member',base_source.replace('selectedActive = selectedUser.active','selectedActive = selectedId.active'),'selected field projections require a selected record, not a scalar value')
expect_rejection('readonly',base_source.replace('selectedIndex = 99','selectedUser = users[selectedIndex]'),'selected projections are read-only')
expect_rejection('getter',base_source.replace('<p>{selectedName}</p>','<p>{selectedName()}</p>'),'selectedName is a value, not a callable getter','GANDR-R001')
expect_rejection('derived-write',base_source.replace('<span>{doubled}</span>','<span onClick={() => doubled = 1}>{doubled}</span>'),'props and derived signals are read-only')
print('PASS B013 selected record/scalar projection source, O2 Wasm and transactional bounds')
