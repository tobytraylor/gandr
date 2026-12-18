#!/usr/bin/env python3
"""Build and run the native Goose GSX formatter with ASan/UBSan."""
from pathlib import Path
import shlex,shutil,subprocess,sys
root=Path(__file__).resolve().parents[1];cc=shutil.which('gcc')
if not cc:raise SystemExit('GCC is required for formatter sanitizer checks')
out=root/'build';out.mkdir(exist_ok=True);wrapper=out/'cc-formatter-sanitize'
wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
binary=out/'gsxfmt-asan'
subprocess.run([str(root/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(binary),str(root/'tools/format.goose')],cwd=root,check=True)
subprocess.run([sys.executable,str(root/'scripts/check-formatter.py'),'--formatter',str(binary),'--sanitize'],cwd=root,check=True)
