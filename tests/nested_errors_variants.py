#!/usr/bin/env python3
"""Execute nested-error Reveal policies and the eight-boundary limit."""
from pathlib import Path
import subprocess, json, shutil, os
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/nested-error-variants';OUT.mkdir(exist_ok=True)
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';reports=[]
head='''fn Failure(error:FailureInfo,reset:fn()){return(<div role="alert"><p>{error.message}</p><button onClick={()=>reset()}>Retry</button></div>);}
fn Panel(input:i64){signal result=loadPair(input);effect(result){value=>print(value);}return(<p>{result}</p>);}
'''
def error(child):return '<Errored fallback={Failure}>'+child+'</Errored>'
def loading(child):return '<Loading fallback={<p>Wait</p>}>'+child+'</Loading>'
for name,policy,count in [('sequential','sequential',2),('together','together',2),('natural','natural',2),('eight-errors','natural',8)]:
 folder=OUT/name;folder.mkdir(exist_ok=True)
 slots=[]
 for i in range(count):
  panel='<Panel input={input+'+str(i*20)+'}/>'
  slots.append(loading(error(error(panel)) if count==2 and i==0 else error(panel)))
 (folder/'App.gsx').write_text(head+'fn App(){signal input=3;return(<Reveal order="'+policy+'">'+''.join(slots)+'</Reveal>);}')
 subprocess.run(['scripts/gsxc',str(folder/'App.gsx'),'--async-view','--functions','examples/async/Parallel.gsx','--support','examples/async/signal-capabilities.goose','--support-namespace','async_signal_model_support','--namespace','variant_model','--out',str(folder)],cwd=ROOT,check=True)
 code='''import std;import os;import variant_model;import variant_model_owner;import async_tasks from "__TASKS__";
namespace model=variant_model;namespace owner=variant_model_owner;namespace q=async_tasks;
var m=owner::empty();
fn check(ok:bool,label:const u8[:]){assert(ok);print("PASS ",label);}
fn gather()->q::Work[>..]{var work:q::Work[>..]=[];loop{let w,ok=owner::take_work(m);if !ok{break;}if w.kind==q::START{work.push(w);}}return work;}
fn answer(w:q::Work){var text:u8[>..]=[];format(text,w.request.key);owner::complete(m,w.ticket,200,text);}
fn save(index:i64){let argv=args();if argv.len>index{let image:model::State[1]=[m.published];assert(write_file(argv[index],to_bytes(image)));}}
fn success(){m=owner::begin();let work=gather();check(work.len==__WORK__,"all slot work starts eagerly");save(1);for w in work{answer(w);}check(model::valid(m.published)&&m.published.error_visible==0,"complete success is valid");save(2);owner::dispose(m);}
fn failure(){m=owner::begin();let work=gather();__FAIL__ save(3);owner::dispose(m);}
fn main(){success();failure();}
'''.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__WORK__',str(count*2))
 if count==2:
  fail='''answer(work[2]);answer(work[3]);check(m.published.loading_content==__MASK__,"Reveal applies its own first-readiness policy");
owner::complete(m,work[0].ticket,500,"private");check(m.published.error_visible==2,"nearest nested error handles first-slot failure");
check(m.published.loading_content==3&&model::valid(m.published),"handled failure releases remaining slots without fabricating a result");'''.replace('__MASK__','2' if policy=='natural' else '0')
 else:
  fail='''owner::complete(m,work[14].ticket,500,"");owner::complete(m,work[2].ticket,500,"");for w in work{answer(w);}
check(m.published.error_visible==130,"eight scopes retain independent safe failures");check(m.published.loading_content==255&&model::valid(m.published),"eight-boundary completed image remains valid");'''
 (folder/'probe.goose').write_text(code.replace('__FAIL__',fail))
 subprocess.run(['scripts/goose','build','--debug','-o',str(folder/'probe'),str(folder/'probe.goose')],cwd=ROOT,check=True)
 r=subprocess.run([str(folder/'probe'),*[str(folder/(p+'.bin'))for p in ['pending','ready','error']]],capture_output=True,text=True,cwd=ROOT);(folder/'native-output.txt').write_text(r.stdout+r.stderr);assert r.returncode==0,(name,r.stdout,r.stderr)
 for source,pages in [('probe.goose','512'),('client.goose','256')]:subprocess.run([str(TOOL/'bin/goosew'),str(folder/source),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages',pages,'-o',str(folder/(source.removesuffix('.goose')+'.wasm'))],cwd=ROOT,check=True)
 cc=folder/'cc-sanitize';cc.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');cc.chmod(0o755)
 subprocess.run(['scripts/goose','build','--debug','--standalone','--cc',str(cc),'-o',str(folder/'probe-asan'),str(folder/'probe.goose')],cwd=ROOT,check=True)
 s=subprocess.run([str(folder/'probe-asan')],capture_output=True,text=True,cwd=ROOT,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'});(folder/'sanitizer-output.txt').write_text(s.stdout+s.stderr);assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(name,s.stdout,s.stderr)
 reports.append({'name':name,'count':count,'cases':len(r.stdout.strip().splitlines()),'failedSlots':[0]if count==2 else[1,7]});print('PASS',name,flush=True)
(OUT/'checks.json').write_text(json.dumps({'profiles':reports,'nativeWasmBuilt':True,'sanitizers':True,'fullSuiteRun':False},indent=2)+'\n')
