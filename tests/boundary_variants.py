#!/usr/bin/env python3
"""Additional actual-source composition profiles and sanitizer probes."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import subprocess,os,json,shutil
import sys
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'));spec=spec_from_file_location('bb',ROOT/'scripts/build-boundaries.py');b=module_from_spec(spec);spec.loader.exec_module(b)
source=(ROOT/'examples/async/RevealErrored.gsx').read_text();profiles=[]
for mode,order in [('sequential',1),('together',2),('natural',3)]:
 for slot in [0,1]:
  if mode=='sequential' and slot==0:continue
  name=mode+'-'+str(slot);folder=ROOT/'build/boundary-variants'/name;folder.mkdir(parents=True,exist_ok=True)
  text=source.replace('order="sequential"','order="'+mode+'"')
  if slot:
   first=text.index('                <Loading');end=text.index('            </Reveal>',first);parts=text[first:end].split('                <Loading',2);assert len(parts)==3
   text=text[:first]+'                <Loading'+parts[2]+'                <Loading'+parts[1]+text[end:]
  entry=folder/'Profile.gsx';entry.write_text(text);b.build('reveal-error',entry,folder,folder/'client.wasm')
  code=(ROOT/'tests/fixtures/boundaries/reveal-error.goose').read_text().replace('__MODEL__','reveal_errored').replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__ORDER__',str(order)).replace('__SLOT__',str(slot));(folder/'conformance.goose').write_text(code)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
  run=subprocess.run([str(folder/'conformance'),str(folder/'pending.bin'),str(folder/'ready.bin'),str(folder/'error.bin')],capture_output=True,text=True);(folder/'native-output.txt').write_text(run.stdout+run.stderr);assert run.returncode==0,(name,run.stdout,run.stderr)
  subprocess.run([str(b.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','512','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
  wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
  san=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'sanitizer-output.txt').write_text(san.stdout+san.stderr);assert san.returncode==0 and san.stdout==run.stdout and not san.stderr,(name,san.stdout,san.stderr)
  profiles.append({'name':name,'cases':len(run.stdout.strip().splitlines())});print('PASS',name,flush=True)
(ROOT/'build/boundary-variants/checks.json').write_text(json.dumps({'profiles':profiles,'fullSuiteRun':False},indent=2)+'\n')
