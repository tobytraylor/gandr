#!/usr/bin/env python3
"""Native document outline checks; optional ASan/UBSan, without a listener."""
from pathlib import Path
import argparse,json,os,shlex,shutil,subprocess
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--sanitize',action='store_true');args=parser.parse_args()
out=root/'build/docs-navigation';out.mkdir(exist_ok=True)
extra=[]
if args.sanitize:
 cc=shutil.which('gcc');assert cc
 wrapper=out/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
 extra=['--standalone','--cc',str(wrapper)]
binary=out/('checks-asan' if args.sanitize else 'checks')
subprocess.run([str(root/'scripts/goose'),'build','--debug',*extra,'-o',str(binary),str(root/'tests/docs_navigation.goose')],cwd=root,check=True)
env=dict(os.environ)
if args.sanitize:env.update(ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
result=subprocess.run([str(binary)],cwd=root,env=env,check=True,capture_output=True,text=True);assert not result.stderr,result.stderr
checks=[line[5:] for line in result.stdout.splitlines() if line.startswith('PASS ')];assert len(checks)==8
print(result.stdout,end='')
(root/'build'/('docs-navigation-sanitizer-checks.json' if args.sanitize else 'docs-navigation-native-checks.json')).write_text(json.dumps({'checks':checks,'sanitized':args.sanitize,'leakSanitizer':'disabled' if args.sanitize else None},indent=2)+'\n')
