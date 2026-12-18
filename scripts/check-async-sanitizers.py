#!/usr/bin/env python3
"""Run generated scalar async frames under native address/undefined sanitizers."""
from pathlib import Path
import json
import os
import shlex
import shutil
import subprocess
root=Path(__file__).resolve().parents[1]
cc=shutil.which('gcc')
if not cc: raise SystemExit('GCC is required for async sanitizer checks')
checks=[]
for name in ['compiled_async','async_semantics','async_multi_arguments','async_booleans','async_signals','async_signal_dependencies','async_records','async_zero_arguments']:
    out=root/'build'/name
    wrapper=out/'cc-sanitize'
    wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n'); wrapper.chmod(0o755)
    binary=out/'conformance-asan'
    subprocess.run([str(root/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(binary),str(out/'conformance.goose')],cwd=root,check=True)
    environment=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
    actual=subprocess.run([str(binary)],cwd=root,env=environment,capture_output=True,text=True,check=True)
    expected=subprocess.check_output([str(out/'conformance')],cwd=root,text=True)
    assert actual.stdout==expected and not actual.stderr,actual.stderr
    for line in actual.stdout.splitlines():
        if line.startswith('PASS '): checks.append({'fixture':name,'name':line[5:]});print('PASS ASan/UBSan:',line[5:])
(root/'results/async-compiler-sanitizer-checks.json').write_text(json.dumps({'checks':checks,'sanitizers':['address','undefined'],'leakSanitizer':'disabled in this environment; not a leak-free claim'},indent=2)+'\n')
