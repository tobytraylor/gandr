#!/usr/bin/env python3
"""Exercise Markdown/template lowering with an ASan/UBSan compiler."""
from pathlib import Path
import os,shlex,shutil,subprocess,sys
root=Path(__file__).resolve().parents[1]
cc=shutil.which('gcc')
if not cc:raise SystemExit('GCC required for content sanitizer checks')
out=root/'build';wrapper=out/'cc-content-sanitize'
wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
binary=out/'gsxc-content-asan'
subprocess.run([str(root/'scripts/gsguide'),str(root),str(root/'build/compiler-guides')],cwd=root,check=True)
subprocess.run([str(root/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(binary),str(root/'packages/compiler/gsxc.goose')],cwd=root,check=True)
environment=dict(os.environ,GANDR_CONTENT_COMPILER=str(binary),GANDR_CONTENT_REPORT=os.environ.get('GANDR_CONTENT_REPORT',str(root/'build/content-sanitizer-checks.json')),ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
subprocess.run([sys.executable,str(root/'scripts/check-content.py')],cwd=root,env=environment,check=True)
