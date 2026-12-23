#!/usr/bin/env python3
"""Inline enums retain nominal source typing through synchronous frame helpers."""
from pathlib import Path
import hashlib, json, os, re, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
GSXC=Path(os.environ.get('GANDR_GSXC', ROOT/'scripts/gsxc'))
OUT=ROOT/'build/async-inline-enum-helpers';OUT.mkdir(parents=True,exist_ok=True)
SOURCE=ROOT/'examples/async/InlineEnumHelpers.gsx'
SUPPORT=ROOT/'examples/async/capabilities.goose'
WASM=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def run(args,name,env=None):
 with (OUT/(name+'.log')).open('w') as log:subprocess.run([str(a) for a in args],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,env=env,check=True)
def compile(source,out):
 return subprocess.run([str(GSXC),str(source),'--async','--support',str(SUPPORT),'--namespace','inline_enum_model','--out',str(out),'--diagnostics','json'],cwd=ROOT,text=True,capture_output=True)
r=compile(SOURCE,OUT);(OUT/'generate.json').write_text(r.stdout);assert r.returncode==0,r.stdout+r.stderr
names=re.findall(r'\bfn\s+(\w+)\s*\(',SOURCE.read_text());consume=names.index('Consume')
probe=OUT/'probe.goose'
probe.write_text(f'''import std;import inline_enum_model;
import sync_enum_modes from "{ROOT/'examples/async_imports'}";
import async_tasks from "{ROOT/'packages/runtime/tasks'}";namespace q=async_tasks;
fn start(m:inline_enum_model::Program&)->q::Work {{let work,ok=q::take_work(m.scope);assert(ok && work.kind==q::START);return work;}}
fn verify(first:i64,expected:i64) {{
 var m=inline_enum_model::begin(7);let a=start(m);assert(a.request.key==7);var body:u8[>..]=[];format(body,first);
 assert(inline_enum_model::complete(m,a.ticket,200,body));let b=start(m);assert(b.request.key==8 && m.outcome.status==q::PENDING);
 assert(inline_enum_model::complete(m,b.ticket,200,"5"));assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==expected);
}}
fn main() {{
 verify(11,82);verify(-11,39);
 for mode in 2 {{var m=inline_enum_model::begin_function({consume},mode);let work=start(m);assert(inline_enum_model::complete(m,work.ticket,200,"3"));assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==13+10*mode);}}
 for tag in [-1 as i64,2,99] {{
 var m=inline_enum_model::begin_function({consume},tag);
 assert(m.outcome.status==q::FAILED && m.outcome.error.kind==q::INVALID);
 loop {{let work,ok=q::take_work(m.scope);if !ok {{break;}}assert(work.kind!=q::START);}}
}}
 print("PASS inline enum helpers, mixed nominal imports and two waits");
}}
''')
run([ROOT/'scripts/goose','build','--debug','-o',OUT/'probe',probe],'native-build');run([OUT/'probe'],'native-run')
run([WASM/'bin/goosew',probe,'--stdlib',WASM/'stdlib-web','-O2','-o',OUT/'probe.wasm'],'wasm-build')
runner=OUT/'runner.mjs'
runner.write_text('''import assert from 'node:assert/strict';import{readFileSync}from'node:fs';
import{createGooseImports}from'../../packages/browser/vendor/runtime.js';import{createMemoryAccess}from'../../packages/browser/vendor/memory.js';
const state={memory:null,memory64:false,reserve:null};const memory=createMemoryAccess(state);let output='';
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_INLINE_WASM)),{goose:createGooseImports(memory,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.match(output,/PASS inline enum helpers/);console.log(output.trim());
''')
run(['node',runner],'wasm-run',dict(os.environ,GANDR_INLINE_WASM=str(OUT/'probe.wasm')))
def inventory():return {str(p.relative_to(OUT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in OUT.rglob('*') if p.is_file()}
saved=inventory()
negative=ROOT/'build/async-inline-enum-negative'
(negative/'modes').mkdir(parents=True,exist_ok=True)
shutil.copy2(ROOT/'examples/async_imports/sync_enum_modes.goose',negative/'modes/sync_enum_modes.goose')
for label,old,new in [('other-inline','relay(false, mode)','relay(false, OtherMode.warm)'),('imported-is-distinct','mix(mode, sync_enum_modes::Mode.warm)','mix(sync_enum_modes::Mode.warm, sync_enum_modes::Mode.warm)')]:
 source=negative/(label+'.gsx');source.write_text(SOURCE.read_text().replace('../async_imports/sync_enum_modes','./modes').replace(old,new,1))
 r=compile(source,OUT)
 (negative/(label+'.json')).write_text(r.stdout)
 assert r.returncode!=0 and 'async function argument type does not match its declaration' in r.stdout,r.stdout+r.stderr
 assert inventory()==saved,label
source=negative/'empty-inline.gsx'
source.write_text(SOURCE.read_text().replace('../async_imports/sync_enum_modes','./modes')+'\nenum Empty {}\nfn invalid(value: Empty) -> i64 { return 0; }\n')
r=compile(source,OUT)
assert r.returncode!=0 and not r.stderr,r.stdout+r.stderr
assert json.loads(r.stdout)['code']=='GANDR-M004',r.stdout
assert inventory()==saved,'empty inline signature changed valid outputs'
(OUT/'report.json').write_text(json.dumps({'status':'passed','nativeAndActualWasm':True,'warm':82,'cold':39,'invalidTags':[-1,2,99],'inlineAndImportedNominalDistinct':True,'emptyInlineSignatureRejected':True,'priorOutputPreserved':True,'twoAwaits':True,'zeroArgumentEnumResult':True,'scope':'standalone inline enums; no inline enum UI state or RPC widening'},indent=2)+'\n')
print('PASS inline enum helper native/Wasm and nominal rejection')
