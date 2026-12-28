#!/usr/bin/env python3
"""Build the compiler-generated owned record/string server-function component and native registry."""
from pathlib import Path
from example_profile import build_test_fixtures
import subprocess
root=Path(__file__).resolve().parents[1]; out=root/'build/async_records'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/async_records/Component.gsx','--async-view',
    '--functions','examples/async_records/Functions.gsx','--server-functions','examples/async_records/Server.gsx',
    '--support','examples/async_records/capabilities.goose','--namespace','record_function_model','--out',str(out)],cwd=root,check=True)
(out/'record_function_page.goose').write_bytes((root/'examples/async_records/page.goose').read_bytes())
if not build_test_fixtures():
    subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
                    '--wasm-max-pages','256','-o',str(root/'build/public/async-records.wasm')],cwd=root,check=True)
    raise SystemExit(0)

(out/'conformance.goose').write_bytes((root/'examples/async_records/conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
    '--wasm-max-pages','256','-o',str(root/'build/public/async-records.wasm')],cwd=root,check=True)

subprocess.run([str(tool/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
    '--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=root,check=True)

# Exercise the advertised four-job bound without adding a public demo route.
four=root/'build/record_four'; four.mkdir(exist_ok=True)
(four/'Component.gsx').write_text('fn App(){signal input=17;signal a=loadUser(input);signal b=loadUser(input+1);signal c=loadUser(input+2);signal d=loadUser(input+3);effect(input){value=>print(a.name,value);}return (<button onClick={() => input++}>Next</button>);}')
subprocess.run([str(root/'scripts/gsxc'),str(four/'Component.gsx'),'--async-view','--functions','examples/async_records/Functions.gsx',
    '--server-functions','examples/async_records/Server.gsx','--support','examples/async_records/capabilities.goose',
    '--support-namespace','record_function_model_support','--namespace','record_four_model','--out',str(four)],cwd=root,check=True)
(four/'initial.goose').write_text('''import std; import os; import record_four_model; import record_four_model_owner; import async_tasks from "../../packages/runtime/tasks";
fn main(){var state=record_four_model_owner::begin();loop {let work,ok=record_four_model_owner::take_work(state);if !ok {break;}if work.kind==async_tasks::START {var text:u8[>..]=[];format(text,work.request.key);assert(record_four_model_owner::complete(state,work.ticket,200,text));}}assert(state.has_view);let image:record_four_model::State[1]=[state.published];assert(write_file("build/record_four/state.bin",to_bytes(image)));}
''')
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(four/'initial'),str(four/'initial.goose')],cwd=root,check=True)
subprocess.run([str(four/'initial')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(four/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
    '--wasm-max-pages','256','-o',str(four/'client.wasm')],cwd=root,check=True)
