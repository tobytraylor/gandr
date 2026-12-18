#!/usr/bin/env python3
"""Explicit policy tables for nested Reveal; native/Wasm and sanitizer parity."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import json,os,subprocess,shutil,sys
ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('reveal_builder',ROOT/'scripts/build-reveal.py');b=module_from_spec(spec);spec.loader.exec_module(b)
# Each tuple is (visible masks after 3/4/1/2, after 2/1/4/3, legal committed masks).
TABLE={
 ('sequential','sequential'):([0,0,1,15],[0,3,3,15],[0,1,3,7,15]),
 ('sequential','together'):([0,0,1,15],[0,1,1,15],[0,1,7,15]),
 ('sequential','natural'):([0,0,5,15],[0,3,3,15],[0,1,3,5,7,15]),
 ('together','sequential'):([0,0,0,15],[0,0,11,15],[0,11,15]),
 ('together','together'):([0,0,0,15],[0,0,0,15],[0,15]),
 ('together','natural'):([0,0,13,15],[0,0,11,15],[0,11,13,15]),
 ('natural','sequential'):([0,8,9,15],[2,3,11,15],[0,1,2,3,6,7,8,9,10,11,14,15]),
 ('natural','together'):([0,8,9,15],[0,1,9,15],[0,1,6,7,8,9,14,15]),
 ('natural','natural'):([4,12,13,15],[2,3,11,15],list(range(16))),
}
# These sources are fixtures; actual app and public comparison are separate builds.
source=(ROOT/'tests/fixtures/reveal/NestedPolicies.gsx').read_text()
profiles=[p for p in json.loads((ROOT/"build/nested-reveal/policy-checks.json").read_text())["profiles"] if p['name'] not in ['deep','sever']] if "--edges-only" in sys.argv else []
for (outer,inner),(first,second,legal) in ([] if "--edges-only" in sys.argv else TABLE.items()):
 for collapsed in [False,True]:
  name=outer+'-'+inner+('-collapsed' if collapsed else '');folder=ROOT/'build/nested-reveal-policies'/name;folder.mkdir(parents=True,exist_ok=True)
  entry=folder/'Profile.gsx';entry.write_text(source.replace('__OUTER__',outer).replace('__INNER__',inner).replace('__COLLAPSED__',str(collapsed).lower()))
  m=b.build(entry,folder,folder/'client.wasm',False)
  assert m['format']==12 and m['componentOwnership']==8
  assert m['reveal']==[{'id':0,'order':outer,'collapsed':collapsed,'members':[{'loading':0},{'reveal':1},{'loading':3}],'parent':-1},{'id':1,'order':inner,'collapsed':collapsed,'members':[{'loading':1},{'loading':2}],'parent':0}]
  fallback=1 if collapsed and outer=='sequential' else 11 if collapsed and inner=='sequential' else 15
  code=(ROOT/'tests/fixtures/reveal/nested.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__FIRST__',str(first)).replace('__SECOND__',str(second)).replace('__LEGAL__',str(sum(1<<i for i in legal))).replace('__FALLBACK__',str(fallback))
  (folder/'conformance.goose').write_text(code)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
  run=subprocess.run([str(folder/'conformance'),str(folder/'pending.bin'),str(folder/'ready.bin')],capture_output=True,text=True);(folder/'native-output.txt').write_text(run.stdout+run.stderr);assert run.returncode==0,(name,run.stdout,run.stderr)
  subprocess.run([str(b.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
  wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
  san=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'sanitizer-output.txt').write_text(san.stdout+san.stderr);assert san.returncode==0 and san.stdout==run.stdout and not san.stderr,(name,san.stdout,san.stderr)
  profiles.append({'name':name,'cases':len(run.stdout.strip().splitlines())});print('PASS nested policy',name,flush=True)
out=ROOT/'build/nested-reveal';out.mkdir(exist_ok=True);(out/'policy-checks.json').write_text(json.dumps({'profiles':profiles,'fullSuiteRun':False},indent=2)+'\n')
for name in ['deep','sever']:
 folder=ROOT/'build/nested-reveal-policies'/name
 m=b.build(ROOT/'tests/fixtures/reveal'/(name.title()+'.gsx'),folder,folder/'client.wasm',False)
 if name=='deep':assert [g['parent'] for g in m['reveal']]==[-1,0,1]
 else:assert [g['members'] for g in m['reveal']]==[[0,3],[1,2],[4]] and m['loading'][1]['parent']==0
 (folder/'conformance.goose').write_text((ROOT/'tests/fixtures/reveal'/(name+'.goose')).read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
 subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
 run=subprocess.run([str(folder/'conformance'),str(folder/'ready.bin'),str(folder/'ready.html')],capture_output=True,text=True);(folder/'native-output.txt').write_text(run.stdout+run.stderr);assert run.returncode==0,(name,run.stdout,run.stderr)
 subprocess.run([str(b.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
 wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
 subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
 san=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'sanitizer-output.txt').write_text(san.stdout+san.stderr);assert san.returncode==0 and san.stdout==run.stdout and not san.stderr,(name,san.stdout,san.stderr)
 profiles.append({'name':name,'cases':len(run.stdout.strip().splitlines())});print('PASS nested policy',name,flush=True)
(out/'policy-checks.json').write_text(json.dumps({'profiles':profiles,'fullSuiteRun':False},indent=2)+'\n')
