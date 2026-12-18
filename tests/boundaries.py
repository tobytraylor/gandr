#!/usr/bin/env python3
"""Build canonical boundary examples and focused native/Wasm/sanitizer probes."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import subprocess,json,shutil,os,argparse
import sys
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'))
spec=spec_from_file_location('boundary_builder',ROOT/'scripts/build-boundaries.py');b=module_from_spec(spec);spec.loader.exec_module(b)
p=argparse.ArgumentParser();p.add_argument('--profile',choices=b.PROFILES,default='children');args=p.parse_args();name=args.profile
m=b.build(name);_,namespace,slug=b.PROFILES[name];folder=ROOT/'build'/slug
code=(ROOT/'tests/fixtures/boundaries'/(name+'.goose')).read_text().replace('__MODEL__',namespace).replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__ORDER__','1').replace('__SLOT__','0')
(folder/'conformance.goose').write_text(code)
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(folder/'conformance'),str(folder/'pending.bin'),str(folder/'ready.bin'),str(folder/'error.bin')],capture_output=True,text=True);(folder/'native-output.txt').write_text(r.stdout+r.stderr);print(r.stdout,end='');assert r.returncode==0,r.stderr
subprocess.run([str(b.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','512','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
s=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'sanitizer-output.txt').write_text(s.stdout+s.stderr);assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
(folder/'lifecycle-checks.json').write_text(json.dumps({'profile':name,'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'sanitizers':True,'fullSuiteRun':False},indent=2)+'\n')
