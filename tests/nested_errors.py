#!/usr/bin/env python3
from pathlib import Path
import subprocess,os,shutil,json,importlib.util,sys
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'));OUT=ROOT/'build/nested-errors';spec=importlib.util.spec_from_file_location('builder',ROOT/'scripts/build-nested-errors.py');b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b);b.build()
source=OUT/'conformance.goose';source.write_text((ROOT/'tests/fixtures/nested-errors/conformance.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
subprocess.run(['scripts/goose','build','--debug','-o',str(OUT/'conformance'),str(source)],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'conformance'),*[str(OUT/(p+'.bin'))for p in ['pending','ready','error']],str(OUT)],cwd=ROOT,capture_output=True,text=True);(OUT/'native-output.txt').write_text(r.stdout+r.stderr);print(r.stdout,end='',flush=True);assert r.returncode==0,r.stderr
subprocess.run([str(b.TOOL/'bin/goosew'),str(source),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','512','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
cc=OUT/'cc-sanitize';cc.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');cc.chmod(0o755)
subprocess.run(['scripts/goose','build','--debug','--standalone','--cc',str(cc),'-o',str(OUT/'conformance-asan'),str(source)],cwd=ROOT,check=True)
s=subprocess.run([str(OUT/'conformance-asan')],cwd=ROOT,capture_output=True,text=True,env={**os.environ,'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'});(OUT/'sanitizer-output.txt').write_text(s.stdout+s.stderr);assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
(OUT/'checks.json').write_text(json.dumps({'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'sanitizers':True,'fullSuiteRun':False},indent=2)+'\n')
