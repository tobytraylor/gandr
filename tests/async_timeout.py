#!/usr/bin/env python3
"""Configured task deadline boundaries and CLI guards; no wall-clock waits."""
from pathlib import Path
import subprocess,json,os
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/async-timeout';OUT.mkdir(parents=True,exist_ok=True)
base=[str(ROOT/'scripts/gsxc'),'examples/async/Reveal.gsx','--async-view','--functions','examples/async/RevealFunctions.gsx','--support','examples/async/reveal-capabilities.goose','--support-namespace','reveal_support','--namespace','timing_model']
checks=[]
def compile(name,flags):
 p=OUT/name;r=subprocess.run(base+['--out',str(p)]+flags,cwd=ROOT,capture_output=True,text=True);(OUT/(name+'.log')).write_text(r.stdout+r.stderr);return r,p
schemas={}
for name,flags,timeout in [('default',[],1000),('explicit-default',['--async-timeout-ms','1000'],1000),('slow',['--async-timeout-ms','15000'],15000)]:
 r,p=compile(name,flags);assert r.returncode==0,r.stderr;schemas[name]=json.loads((p/'manifest.json').read_text())['schema'];assert f'const DEFAULT_TIMEOUT_MS:i64={timeout};' in (p/'timing_model_tasks.goose').read_text();checks.append(name)
 if name=='explicit-default':continue
 code='''import std;
import timing_model_tasks;
import async_tasks from "__TASKS__";
fn main(){var m=timing_model_tasks::begin_arguments(2,[1,1,1]);assert(async_tasks::deadline(m.scope)==__TIMEOUT__);timing_model_tasks::advance(m,__BEFORE__);assert(m.outcome.status==async_tasks::PENDING);timing_model_tasks::advance(m,__TIMEOUT__);assert(m.outcome.status==async_tasks::TIMED_OUT);print("PASS exact configured task deadline");}
'''.replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__TIMEOUT__',str(timeout)).replace('__BEFORE__',str(timeout-1))
 (p/'probe.goose').write_text(code);subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(p/'probe'),str(p/'probe.goose')],cwd=ROOT,check=True);run=subprocess.run([str(p/'probe')],capture_output=True,text=True);assert run.returncode==0,run.stderr;(p/'native.txt').write_text(run.stdout)
 tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';subprocess.run([str(tool/'bin/goosew'),str(p/'probe.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(p/'probe.wasm')],cwd=ROOT,check=True)
assert schemas['default']==schemas['explicit-default'] and schemas['default']!=schemas['slow'];checks.append('non-default policy changes resumable schema; explicit default preserves it')
for name,flags in [('zero',['0']),('negative',['-1']),('too-large',['60001']),('text',['slow']),('missing',[]),('duplicate',['1000','--async-timeout-ms','15000'])]:
 r,p=compile(name,['--async-timeout-ms']+flags);assert r.returncode!=0 and '--async-timeout-ms' in r.stderr;checks.append('reject '+name)
r=subprocess.run([str(ROOT/'scripts/gsxc'),'website/snippets/Counter.gsx','--out',str(OUT/'wrong-profile'),'--async-timeout-ms','15000'],cwd=ROOT,capture_output=True,text=True);assert r.returncode!=0 and 'requires an async profile' in r.stderr;checks.append('reject synchronous profile')
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'timeout policy checks passed')
