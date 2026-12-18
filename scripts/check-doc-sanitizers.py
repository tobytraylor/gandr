#!/usr/bin/env python3
"""Exercise the Goose documentation extractor/verifier under native ASan/UBSan."""
from pathlib import Path
import os
import shlex
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
cc = shutil.which('gcc')
if not cc:
    raise SystemExit('GCC is required for documentation sanitizer checks')
out = root/'build'
out.mkdir(exist_ok=True)
wrapper = out/'cc-doc-sanitize'
wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n')
wrapper.chmod(0o755)
binary = out/'gsdoc-asan'
subprocess.run([str(root/'scripts/goose'), 'build', '--debug', '--standalone', '--cc', str(wrapper),
                '-o', str(binary), str(root/'tools/doctest.goose')], cwd=root, check=True)
environment = dict(os.environ, GANDR_DOC_TOOL=str(binary),
                   ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',
                   UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
subprocess.run([sys.executable, str(root/'scripts/check-doc-examples.py')], cwd=root,
               env=environment, check=True)
