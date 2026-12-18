#!/usr/bin/env python3
"""Build the real comparison, then exercise twelve jobs and keyed subtree replay."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import os,subprocess,shutil
ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('reveal_builder',ROOT/'scripts/build-reveal.py');b=module_from_spec(spec);spec.loader.exec_module(b)
b.build();folder=ROOT/'build/reveal'
(folder/'conformance.goose').write_text((ROOT/'tests/fixtures/reveal/comparison.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(folder/'conformance'),str(folder/'pending.bin'),str(folder/'ready.bin')],capture_output=True,text=True);(folder/'native-output.txt').write_text(r.stdout+r.stderr);print(r.stdout,end='');assert r.returncode==0,r.stderr
subprocess.run([str(b.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
w=folder/'cc-sanitize';w.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');w.chmod(0o755)
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(w),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
s=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'));(folder/'sanitizer-output.txt').write_text(s.stdout+s.stderr);assert s.returncode==0 and s.stdout==r.stdout and not s.stderr,(s.stdout,s.stderr)
