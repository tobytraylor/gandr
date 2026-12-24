#!/usr/bin/env python3
"""Canonical native/browser owner parity, resumption snapshots and sanitizers."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import sys,subprocess,json,os,shutil,argparse,re
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'))
spec=spec_from_file_location('server_boundary_builder',ROOT/'scripts/build-server-boundaries.py');b=module_from_spec(spec);spec.loader.exec_module(b)
ANSWER='''fn answer(m:owner::Owner&,w:q::Work,status:i32=200){var body:u8[>..]=[];var value=w.request.key;if w.request.operation==2{let packet=w.request.bytes[..w.request.size];let split=find(packet,"\\n");assert(split>=0);let response=packet[split+1..];if starts_with(response,"GSXA1\\n"){var r=av::Reader{at:6};if packet[..split]==LOOKUP_URL {let text=av::string(r,response);let query=av::view(text);value=if query=="revenue"{20}else if query=="orders"{30}else if query=="visitors"{40}else if query=="inventory"{50}else{0};}else{value=av::integer(r,response)+17;}assert(r.ok&&r.at==response.len);}else{let parsed,ok=parse_int(response);assert(ok);value=parsed+17;}}else{assert(w.request.operation==1);}format(body,value);assert(owner::complete(m,w.ticket,status,body));}'''
def main():
 p=argparse.ArgumentParser();p.add_argument('--profile',choices=b.PROFILES,default='loading');p.add_argument('--entry',type=Path);p.add_argument('--out',type=Path);p.add_argument('--order',default='1');p.add_argument('--slot',default='0');a=p.parse_args();profile=a.profile;folder=a.out or ROOT/('build/apps/dashboard' if profile=='dashboard' else 'build/server-'+profile);m=b.build(profile,entry=a.entry,out=a.out,public=(folder/'app.wasm') if a.out else None);_,namespace,slug=b.PROFILES[profile];reports=[]
 if profile in ['loading','dashboard']:code=(ROOT/'tests/fixtures/server-boundaries'/(profile+'.goose')).read_text().replace('__ANSWER__',ANSWER)
 else:
  code=(ROOT/'tests/fixtures/boundaries'/('loading-error.goose' if profile=='errored' else 'reveal-error.goose')).read_text();start=code.index('fn answer(');end=code.index('\n',start);code=code[:start]+ANSWER+code[end:]
  # Only the Loading/Errored fixture asserts loadPair(3)'s local result14.
  # The server adapter adds17 to each backend result, making that value82.
  if profile=='errored':
   code,v3_replacements=re.subn(r'm\.published\.v3\s*==\s*14','m.published.v3 == 82',code,count=1)
   assert v3_replacements==1,'server boundary fixture must contain exactly one v3 retry assertion'
  code=code.replace('__ORDER__',a.order).replace('__SLOT__',a.slot)
 registry=json.loads((folder/'server-functions.json').read_text());lookup=next((f['url'] for f in registry['functions'] if f['name']=='metricByName'),'')
 code,model_namespace_replacements=re.subn(r'namespace\s+model\s*=', 'import async_tasks.async_values;\nnamespace av=async_values;\nnamespace model =', code, count=1)
 assert model_namespace_replacements==1,'server boundary fixture must expose exactly one model namespace'
 code=code.replace('fn check(', 'const LOOKUP_URL='+json.dumps(lookup)+';\nfn check(',1)
 for target in ['native','browser']:
  module=namespace+('_browser' if target=='browser' else '');out=folder/('probe-'+target);out.mkdir(exist_ok=True);source=out/'conformance.goose';source.write_text(code.replace('__MODEL__',module).replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('import '+module+';','import '+module+' from "..";').replace('import '+module+'_owner;','import '+module+'.'+module+'_owner;'))
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(source)],cwd=ROOT,check=True)
  r=subprocess.run([str(out/'conformance'),str(out/'pending.bin'),str(out/'ready.bin'),str(out/'error.bin')],capture_output=True,text=True);(out/'native-output.txt').write_text(r.stdout+r.stderr);assert r.returncode==0,(r.stdout,r.stderr)
  subprocess.run([str(b.TOOL/'bin/goosew'),str(source),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','512','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
  wrapper=out/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(out/'conformance-asan'),str(source)],cwd=ROOT,check=True)
  s=subprocess.run([str(out/'conformance-asan')],capture_output=True,text=True,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'});(out/'sanitizer-output.txt').write_text(s.stdout+s.stderr);assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
  reports.append({'target':target,'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'sanitizers':True});print('PASS',slug,target,len(r.stdout.strip().splitlines()),flush=True)
 assert (folder/'probe-native/ready.bin').read_bytes()==(folder/'probe-browser/ready.bin').read_bytes()
 (folder/'lifecycle-checks.json').write_text(json.dumps({'reports':reports,'completedNativeBrowserStateParity':True,'fullSuiteRun':False},indent=2)+'\n')
if __name__=='__main__':main()
