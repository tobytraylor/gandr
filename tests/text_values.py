#!/usr/bin/env python3
from pathlib import Path
import subprocess,importlib.util,sys,os,shutil,json
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'))
spec=importlib.util.spec_from_file_location('text_builder',ROOT/'scripts/build-text.py');b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)
for slug,(_,entry,namespace)in b.PROFILES.items():
 m=b.build(slug);out=ROOT/'build'/slug
 stage='model::stage(s,q,0,model::commit);';repeat=stage;expected='Gandr'
 extra=''
 if slug=='text-inputs':
  expected='héllo 🪿';stage='model::stage(s,q,0,0,-1,"héllo 🪿",true,model::commit);';repeat=stage
  extra='''var bytes:u8[257]=[120;257];check(model::stage(s,q,0,0,-1,bytes,true,model::commit)==0&&q.mask==0,"oversized input rejects without truncation");let bad:u8[1]=[255];check(model::stage(s,q,0,0,-1,bad,true,model::commit)==0&&q.mask==0,"invalid UTF-8 event rejects without publication");check(model::stage(s,q,0,model::commit)==0,"text event without its typed payload rejects");'''
 code=(ROOT/'tests/fixtures/text/conformance.goose').read_text().replace('__MODEL__',namespace).replace('__STAGE__',stage).replace('__REPEAT__',repeat).replace('__EXPECTED__',expected).replace('__INPUT_CHECKS__',extra);(out/'conformance.goose').write_text(code)
 subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=ROOT,check=True)
 r=subprocess.run([str(out/'conformance'),str(out/'ready.bin')],capture_output=True,text=True);(out/'native-output.txt').write_text(r.stdout+r.stderr);assert r.returncode==0,(r.stdout,r.stderr)
 subprocess.run([str(b.TOOL/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
 cc=out/'cc-sanitize';cc.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');cc.chmod(0o755)
 subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(cc),'-o',str(out/'conformance-asan'),str(out/'conformance.goose')],cwd=ROOT,check=True)
 s=subprocess.run([str(out/'conformance-asan')],capture_output=True,text=True,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'});assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
 (out/'checks.json').write_text(json.dumps({'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'sanitizers':True,'fullSuiteRun':False},indent=2)+'\n');print('PASS',slug,flush=True)
