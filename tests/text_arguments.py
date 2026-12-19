#!/usr/bin/env python3
from pathlib import Path
import subprocess,json,shutil,os
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/text-arguments';OUT.mkdir(parents=True,exist_ok=True);TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
support=OUT/'support.goose';support.write_text((ROOT/'examples/apps/dashboard/capabilities.goose').read_text().replace('dashboard_model_support','arguments_model_support'))
subprocess.run(['scripts/gsxc','tests/fixtures/text/Arguments.gsx','--async-view','--functions','tests/fixtures/text/ArgumentsFunctions.gsx','--server-functions','tests/fixtures/text/ArgumentsServer.gsx','--support',str(support),'--support-namespace','arguments_model_support','--namespace','arguments_model','--out',str(OUT)],cwd=ROOT,check=True)
meta=json.loads((OUT/'server-functions.json').read_text());ids={f['name']:f['function']for f in meta['functions']};reports=[]
for target in ['native','browser']:
 module='arguments_model'+('_browser'if target=='browser'else'')+'_tasks';directory=OUT/target;directory.mkdir(exist_ok=True)
 code='''import std;
import __MODULE__ from "..";
import async_tasks from "__TASKS__";
import async_tasks.async_values;
namespace model=__MODULE__;namespace q=async_tasks;namespace av=async_values;
fn check(value:bool,text:const u8[:]){assert(value);print("PASS ",text);}
fn complete_all<P>(m:P&,value:i64){loop{let work,ok=q::take_work(m.scope);if !ok{break;}if work.kind==q::START{var body:u8[>..]=[];format(body,value);assert(model::complete(m,work.ticket,200,body));}}}
fn main(){
 var payloads=av::Store{};let text=av::put_text(payloads,"é🪿");var m=model::begin_arguments(0,[text],0,1000,payloads);payloads.bytes[0]=255;
 check(m.outcome.status==q::PENDING,"string arguments are captured before suspension");var work:q::Work[>..]=[];loop{let w,ok=q::take_work(m.scope);if !ok{break;}if w.kind==q::START{work.push(w);}}check(work.len==2,"independent calls with identical string arguments start concurrently");
 for w in work{var body:u8[>..]=[];format(body,__TWIN_RESPONSE__);assert(model::complete(m,w.ticket,200,body));}
 check(m.outcome.status==q::SUCCEEDED&&m.outcome.value==26,"caller storage mutation cannot affect owned suspended arguments");model::dispose(m);
 var p=av::Store{};let a=av::put_text(p,"same");let b=av::put_text(p,"same");var same=model::begin_arguments(__SAME__,[a,b,1,7],0,1000,p);__SAME_COMPLETE__
 check(same.outcome.status==q::SUCCEEDED&&same.outcome.value==1,"separate string handles compare by bytes after awaiting");model::dispose(same);
 var bad=model::begin_arguments(__SAME__,[a,b,2,7],0,1000,p);check(bad.outcome.status==q::FAILED,"noncanonical booleans reject alongside string arguments");model::dispose(bad);
 bad=model::begin_arguments(__ECHO__,[999],0,1000,p);check(bad.outcome.status==q::FAILED,"foreign or missing text handles reject before dispatch");model::dispose(bad);
 var corrupt=p;corrupt.objects[0].cells[1]=257;bad=model::begin_arguments(__ECHO__,[a],0,1000,corrupt);check(bad.outcome.status==q::FAILED,"malformed owned argument storage rejects without a trap");model::dispose(bad);
 var echo=model::begin_arguments(__ECHO__,[a],0,1000,p);__ECHO_COMPLETE__
 var encoded:u8[>..]=[];check(echo.outcome.status==q::SUCCEEDED&&model::encode_result(encoded,echo,__ECHO__)&&encoded=="GSX1\\n4:same\\n","an owned input can be returned after suspension");model::dispose(echo);
 var many=av::Store{};let bytes:u8[256]=[120;256];var handles:i64[4]=[0;4];for i in 4{handles[i]=av::put_text(many,bytes);}var full=model::begin_arguments(__FOUR__,handles,0,1000,many);
 __FOUR_CHECK__
 model::dispose(full);
 var empty=av::Store{};let e=av::put_text(empty,"");var zero=model::begin_arguments(__SCORE__,[e],0,1000,empty);complete_all(zero,7);check(zero.outcome.status==q::SUCCEEDED&&zero.outcome.value==7,"empty text is a valid owned argument");model::dispose(zero);
}'''
 code=code.replace('__MODULE__',module).replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__TWIN_RESPONSE__','7'if target=='native'else'13')
 for token,key in [('SAME','same'),('ECHO','echoText'),('FOUR','four'),('SCORE','score')]:code=code.replace('__'+token+'__',str(ids[key]))
 code=code.replace('__SAME_COMPLETE__','complete_all(same,7);'if target=='native'else'''loop{let w,ok=q::take_work(same.scope);if !ok{break;}if w.kind==q::START{assert(model::complete(same,w.ticket,200,"true"));}}''')
 code=code.replace('__ECHO_COMPLETE__','complete_all(echo,7);'if target=='native'else'''loop{let w,ok=q::take_work(echo.scope);if !ok{break;}if w.kind==q::START{assert(model::complete(echo,w.ticket,200,"GSX1\\n4:same\\n"));}}''')
 code=code.replace('__FOUR_CHECK__','check(full.outcome.status==q::SUCCEEDED&&full.outcome.value==1024,"native argument capture owns four maximum-sized strings");'if target=='native'else'check(full.outcome.status==q::FAILED&&full.outcome.error.kind==q::CAPACITY,"oversized aggregate RPC arguments fail before dispatch without truncation");')
 source=directory/'conformance.goose';source.write_text(code)
 subprocess.run(['scripts/goose','build','--debug','-o',str(directory/'conformance'),str(source)],cwd=ROOT,check=True)
 r=subprocess.run([str(directory/'conformance')],capture_output=True,text=True);(directory/'native-output.txt').write_text(r.stdout+r.stderr);assert r.returncode==0,(r.stdout,r.stderr)
 subprocess.run([str(TOOL/'bin/goosew'),str(source),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','512','-o',str(directory/'conformance.wasm')],cwd=ROOT,check=True)
 cc=directory/'cc-sanitize';cc.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');cc.chmod(0o755)
 subprocess.run(['scripts/goose','build','--debug','--standalone','--cc',str(cc),'-o',str(directory/'conformance-asan'),str(source)],cwd=ROOT,check=True)
 s=subprocess.run([str(directory/'conformance-asan')],capture_output=True,text=True,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'});assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
 reports.append({'target':target,'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'sanitizers':True});print('PASS',target,flush=True)
(OUT/'checks.json').write_text(json.dumps({'reports':reports,'wireVersion':5,'fullSuiteRun':False},indent=2)+'\n')
