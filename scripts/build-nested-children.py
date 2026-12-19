#!/usr/bin/env python3
"""Build the bounded nested-Show async-child fixture into one package root."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async-core-batch/children'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build():
    OUT.mkdir(parents=True,exist_ok=True)
    support=OUT/'nested_capabilities.goose'
    support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('namespace async_signal_model_support;','namespace nested_support;',1))
    subprocess.run([str(ROOT/'scripts/gsxc'),'examples/async/NestedChildren.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(support),'--support-namespace','nested_support','--namespace','nested_model','--out',str(OUT)],cwd=ROOT,check=True)
    conformance=(ROOT/'tests/fixtures/conditional_children/nested_conformance.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks'))
    (OUT/'nested_conformance.goose').write_text(conformance)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'nested_conformance'),str(OUT/'nested_conformance.goose')],cwd=ROOT,check=True)
    native=subprocess.check_output([str(OUT/'nested_conformance')],cwd=ROOT,text=True)
    (OUT/'nested-native-output.txt').write_text(native)
    subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'nested_conformance.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(OUT/'nested_conformance.wasm')],cwd=ROOT,check=True)
    public=ROOT/'build/public';public.mkdir(parents=True,exist_ok=True)
    subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(public/'nested-children.wasm')],cwd=ROOT,check=True)
    adapter=(ROOT/'examples/async/signal-server.goose').read_text()
    adapter=adapter.replace('async_signal_server','nested_children_server').replace('async_signal_model','nested_model').replace('/async-signals','/nested-children')
    adapter=adapter.replace('from "../../packages/runtime/tasks"',f'from "{ROOT}/packages/runtime/tasks"')
    adapter=adapter.replace('Compiled async signals','Nested async children').replace('Initial native SSR waits for ready data. Refresh retains the coherent view. Loading/error boundary APIs and dynamic child ownership are not implemented in this slice.','Toggle the parent and child independently. Hiding the parent cancels nested work; reopening starts a fresh child lifetime.')
    (OUT/'nested_children_server.goose').write_text(adapter)
    snapshot=OUT/'snapshot.goose'
    snapshot.write_text('import std;\nimport os;\nimport nested_model;\nimport nested_model_owner;\nimport async_tasks from "__TASKS__";\nfn main(){let state=nested_model_owner::begin();let image:nested_model::State[1]=[state.published];var html:u8[>..]=[];nested_model::html(html,image[0]);assert(write_file("build/async-core-batch/children/state.bin",bytes_of(image)));assert(write_file("build/async-core-batch/children/body.html",html));}\n'.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'snapshot'),str(snapshot)],cwd=ROOT,check=True)
    subprocess.run([str(OUT/'snapshot')],cwd=ROOT,check=True)

if __name__=='__main__': build()
