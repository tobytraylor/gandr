#!/usr/bin/env python3
"""Focused nested Loading lifecycle builder; no complete suite."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import subprocess,sys,os,shutil
ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('loading_builder',ROOT/'scripts/build-loading.py');builder=module_from_spec(spec);spec.loader.exec_module(builder)
builder.build_nested();out=ROOT/'build/nested_loading'
(out/'conformance.goose').write_text((ROOT/'tests/fixtures/loading/nested.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(out/'conformance'),str(out/'state.bin')],capture_output=True,text=True);(out/'native-output.txt').write_text(r.stdout);print(r.stdout,end='');print(r.stderr,end='',file=sys.stderr);assert r.returncode==0
subprocess.run([str(builder.TOOL/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
if '--sanitize' in sys.argv:
    wrapper=out/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(out/'conformance-asan'),str(out/'conformance.goose')],cwd=ROOT,check=True)
    a=subprocess.run([str(out/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'))
    (out/'sanitizer-output.txt').write_text(a.stdout+a.stderr);assert a.returncode==0 and a.stdout==r.stdout and not a.stderr,(a.stdout,a.stderr)

# A separate three-level/zero-field/sibling fixture exercises lexical scope restoration.
folder=ROOT/'build/nested_depth';folder.mkdir(exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/loading/NestedDepth.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(out/'capabilities.input.goose'),'--support-namespace','nested_loading_support','--namespace','nested_depth','--out',str(folder)],cwd=ROOT,check=True)
(folder/'conformance.goose').write_text((ROOT/'tests/fixtures/loading/nested_depth.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
manifest=__import__('json').loads((folder/'manifest.json').read_text())
assert [b['parent'] for b in manifest['loading']]==[-1,0,1,-1]
assert [b['fields'] for b in manifest['loading']]==[0,10,4,16]
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(folder/'conformance')],capture_output=True,text=True);(folder/'native-output.txt').write_text(r.stdout);print(r.stdout,end='');print(r.stderr,end='',file=sys.stderr);assert r.returncode==0
subprocess.run([str(builder.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
if '--sanitize' in sys.argv:
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
    a=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'))
    (folder/'sanitizer-output.txt').write_text(a.stdout+a.stderr);assert a.returncode==0 and a.stdout==r.stdout and not a.stderr,(a.stdout,a.stderr)
