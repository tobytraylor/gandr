#!/usr/bin/env python3
"""B002: native and generated-client flush across a public scalar RPC lane."""
from contextlib import contextmanager
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
SOURCE = ROOT / 'examples/server_functions/FlushComponent.gsx'


@contextmanager
def proof_directory():
    name = tempfile.mkdtemp(prefix='gandr-server-function-flush-', dir=ROOT / 'build')
    try:
        yield Path(name)
    except BaseException:
        print(f'Retained failed RPC flush artifacts: {name}', flush=True)
        raise
    else:
        shutil.rmtree(name)


def prove(out, source):
    out.mkdir()
    subprocess.run([
        str(ROOT / 'scripts/gsxc'), str(source), '--async-view',
        '--functions', str(ROOT / 'examples/server_functions/Functions.gsx'),
        '--server-functions', str(ROOT / 'examples/server_functions/Server.gsx'),
        '--support', str(ROOT / 'examples/server_functions/capabilities.goose'),
        '--support-namespace', 'server_function_model_support',
        '--namespace', 'rpc_flush_model', '--out', str(out),
    ], cwd=ROOT, check=True)
    probe = out / 'native_probe.goose'
    probe.write_text(f'''import std;
import os;
import rpc_flush_model;
import rpc_flush_model_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=rpc_flush_model; namespace owner=rpc_flush_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) {{ out.clear();loop {{ let w,ok=owner::take_work(m);if !ok {{break;}}out.push(w); }} }}
fn main() {{
    var state=owner::begin();var work:q::Work[>..]=[];gather(state,work);
    assert(work.len==1 && work[0].kind==q::START && work[0].request.key==1);
    assert(owner::complete(state,work[0].ticket,200,"1"));
    assert(state.has_view && model::valid(state.published));
    assert(state.published.v0==1 && state.published.v1==8675312 && state.published.v2==0 && state.published.v3==0);
    var html:u8[>..]=[];model::html(html,state.published);
    assert(write_file("{out / 'initial.html'}",html));
    let image:model::State[1]=[state.published];assert(write_file("{out / 'state.bin'}",to_bytes(image)));
    var publications:i64[2]=[0;2];var count:i64=0;
    owner::stage_with_publish(state,0,[],false,-1) {{ ignored =>
        assert(count<2);publications[count]=state.published.v2;count+=1;
    }};
    assert(count==2 && publications[0]==1 && publications[1]==2 && state.published.v3==0);
    owner::stage(state,1);gather(state,work);
    var first_starts:i64=0;var stale=q::Token{{}};
    for item in work {{if item.kind==q::START {{assert(item.request.key==2);first_starts+=1;stale=item.ticket;}}}}
    assert(first_starts==1);
    assert(state.published.v0==1 && state.published.v1==8675312 && state.current.v0==2);
    owner::stage(state,1);gather(state,work);
    var cancelled:i64=0;var started:i64=0;var current=q::Token{{}};
    for item in work {{
        if item.kind==q::CANCEL_SCOPE && item.ticket.owner==stale.owner {{cancelled+=1;}}
        if item.kind==q::START {{assert(item.request.key==3);started+=1;current=item.ticket;}}
    }}
    assert(cancelled==1 && started==1 && !owner::complete(state,stale,200,"999"));
    assert(owner::complete(state,current,200,"3"));
    assert(state.published.v0==3 && state.published.v1==8675318 && state.published.v2==2 && state.published.v3==2);
    print("PASS native server-function SSR, inline publication and held/superseded flush");
}}
''')
    native = out / 'native_probe'
    subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(probe)], cwd=ROOT, check=True)
    subprocess.run([str(native)], cwd=ROOT, check=True)
    browser_files = [path for path in out.glob('*.goose')
                     if 'browser' in path.name or path.name == 'client.goose']
    assert browser_files
    browser_source = '\n'.join(path.read_text() for path in browser_files)
    for private in ('server_function_model_support', 'privateScore', 'lookupNumber', 'SERVER_ONLY_CAPABILITY_7d10b336'):
        assert private not in browser_source, private
    subprocess.run([
        str(TOOL / 'bin/goosew'), str(out / 'client.goose'), '--stdlib', str(TOOL / 'stdlib-web'),
        '-O2', '--wasm-max-pages', '256', '-o', str(out / 'client.wasm'),
    ], cwd=ROOT, check=True)
    subprocess.run(['node', str(ROOT / 'tests/server_function_flush.mjs')], cwd=ROOT,
                   env={**os.environ, 'GANDR_SERVER_FUNCTION_FLUSH_OUT': str(out)}, check=True)


with proof_directory() as base:
    prove(base / 'callbacks', SOURCE)
    # Exercise the single-owner emitter as well as the authored static callbacks.
    direct = SOURCE.read_text()
    direct = direct[direct.index('fn App()'):]
    direct = direct.replace('<InlineButton onChange={onChange} />',
                            '<button onClick={() => { local+=1; flush(); local+=1; flush(); seen=local; }}>Inline flush</button>')
    direct = direct.replace('<RefreshButton onChange={changeInput} />',
                            '<button onClick={() => { input+=1; flush(); }}>Refresh RPC</button>')
    direct_source = base / 'Direct.gsx'
    direct_source.write_text(direct)
    prove(base / 'direct', direct_source)
print('PASS B002 server-function RPC flush native and generated client Wasm, direct and static callbacks')
