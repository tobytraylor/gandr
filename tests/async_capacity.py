#!/usr/bin/env python3
"""B233 bounded 8/16 async-view capacity and native/Wasm proof."""
from pathlib import Path
import subprocess
import shutil
import tempfile

ROOT=Path(__file__).resolve().parents[1]
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
functions=ROOT/'examples/async/Parallel.gsx'

def source(count):
    declarations=''.join(f'signal value{i}=loadPair(input+{i});' for i in range(count))
    return f'fn App(){{signal input=17;{declarations}return (<main><button onClick={{() => input++}}>Next</button><p>{{value0}}</p></main>);}}'

for count in (8,):
    with tempfile.TemporaryDirectory(prefix=f'gandr-async-{count}-') as directory:
        root=Path(directory); src=root/'Wide.gsx'; out=root/'out'; src.write_text((ROOT/'examples/async/WideSignals.gsx').read_text() if count==8 else source(count))
        support=root/'support.goose'; support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('async_signal_model_support',f'wide_{count}_model_support'))
        subprocess.run([str(ROOT/'scripts/gsxc'),str(src),'--async-view','--functions',str(functions),'--support',str(support),
                        '--support-namespace',f'wide_{count}_model_support','--namespace',f'wide_{count}_model','--out',str(out)],cwd=ROOT,check=True)
        model=out/f'wide_{count}_model.goose'; client=out/'client.goose'
        assert f'const JOBS:i64={count};' in (out/f'wide_{count}_model_owner.goose').read_text()
        subprocess.run([str(TOOL/'bin/goosew'),str(client),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'client.wasm')],cwd=ROOT,check=True)
        assert (out/'client.wasm').read_bytes()[:4]==b'\0asm'
        print(f'{count} signals: client Wasm { (out / "client.wasm").stat().st_size } bytes')
        harness=out/'proof.goose'; ns=f'wide_{count}_model'; owner=f'{ns}_owner'
        harness.write_text(f'''import std; import os; import {ns}; import {owner}; import async_tasks from "{ROOT}/packages/runtime/tasks"; namespace model={ns}; namespace owner={owner}; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&){{out.clear();loop{{let w,ok=owner::take_work(m);if !ok{{break;}}if w.kind==q::START{{out.push(w);}}}}}}
fn main(){{var m=owner::begin();var work:q::Work[>..]=[];gather(m,work);assert(work.len=={count}*2);for i in {count}*2{{let item=copy(work[{count}*2-1-i]);var bytes:u8[>..]=[];format(bytes,item.request.key);assert(owner::complete(m,item.ticket,200,bytes));}}assert(m.has_view&&m.status==q::SUCCEEDED&&model::valid(m.published));owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len=={count}*2);let stale=copy(work[0]);owner::stage(m,0);owner::flush(m);gather(m,work);assert(!owner::complete(m,stale.ticket,200,"999"));for i in {count}*2{{let item=copy(work[{count}*2-1-i]);var bytes:u8[>..]=[];format(bytes,item.request.key);assert(owner::complete(m,item.ticket,200,bytes));}}assert(m.has_view&&m.status==q::SUCCEEDED&&model::valid(m.published));let a=args();if a.len>1{{let image:model::State[1]=[m.published];assert(write_file(a[1],to_bytes(image)));}}if a.len>2{{var html:u8[>..]=[];model::html(html,m.published);assert(write_file(a[2],html));}}print("PASS {count} async signals publish coherently");}}
''')
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'proof'),str(harness)],cwd=ROOT,check=True)
        observed=subprocess.check_output([str(out/'proof'),str(out/'state.bin'),str(out/'initial.html')],cwd=ROOT,text=True); assert f'PASS {count}' in observed
        saved=ROOT/'build/async-capacity-8'; shutil.rmtree(saved,ignore_errors=True); shutil.copytree(out,saved)
with tempfile.TemporaryDirectory(prefix='gandr-async-capacity-reject-') as directory:
    root=Path(directory); src=root/'TooWide.gsx'; src.write_text(source(16))
    result=subprocess.run([str(ROOT/'scripts/gsxc'),str(src),'--async-view','--functions',str(functions),'--support',str(ROOT/'examples/async/signal-capabilities.goose'),'--namespace','too_wide_model','--out',str(root/'out')],cwd=ROOT,text=True,capture_output=True)
    assert result.returncode==1 and 'at most eight' in result.stderr
print('B233 async capacity native/Wasm checks passed')
