#!/usr/bin/env python3
"""Compile actual GSX owners against the failure runtime, native/Wasm/sanitizers."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import subprocess,sys,os,shutil,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/failure_owners';OUT.mkdir(exist_ok=True)
spec=spec_from_file_location('loading_builder',ROOT/'scripts/build-loading.py');builder=module_from_spec(spec);spec.loader.exec_module(builder);builder.build()
for name in ['loading','single']:
 folder=ROOT/'build/loading' if name=='loading' else OUT/'single';folder.mkdir(exist_ok=True)
 if name=='single':
  subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/loading/LegacySingle.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support','build/loading/capabilities.input.goose','--support-namespace','loading_support','--namespace','legacy_model','--out',str(folder)],cwd=ROOT,check=True)
 source=folder/'failure-conformance.goose';source.write_text((ROOT/f'tests/fixtures/failures/generated_{name}.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
 subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'failure-conformance'),str(source)],cwd=ROOT,check=True)
 r=subprocess.run([str(folder/'failure-conformance')],capture_output=True,text=True);(folder/'failure-native-output.txt').write_text(r.stdout+r.stderr);print(r.stdout,end='');print(r.stderr,end='',file=sys.stderr);assert r.returncode==0
 subprocess.run([str(builder.TOOL/'bin/goosew'),str(source),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'failure-conformance.wasm')],cwd=ROOT,check=True)
 if '--sanitize' in sys.argv:
  wrapper=OUT/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
  subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'failure-conformance-asan'),str(source)],cwd=ROOT,check=True)
  a=subprocess.run([str(folder/'failure-conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'failure-sanitizer-output.txt').write_text(a.stdout+a.stderr);assert a.returncode==0 and a.stdout==r.stdout and not a.stderr,(a.stdout,a.stderr)
 manifest=json.loads((folder/'manifest.json').read_text());assert manifest['ownedFailures']==1
