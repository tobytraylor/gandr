#!/usr/bin/env python3
"""Execute SQLite on an externally owned libuv loop; no benchmark/full suite."""
from pathlib import Path
import json,os,subprocess,hashlib
ROOT=Path(__file__).resolve().parents[2]
subprocess.run(['python3',str(ROOT/'extensions/db/build.py'),'--generate-only'],cwd=ROOT,check=True)
env={**os.environ,**json.loads((ROOT/'build/packages/db/dependencies.json').read_text())['environment']}
out=ROOT/'build/packages/db/shared-loop'
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','-o',str(out),str(ROOT/'extensions/db/tests/reactor/SharedLoop.goose')],cwd=ROOT,env=env,check=True)
r=subprocess.run([str(out)],cwd=ROOT,env=env,capture_output=True,text=True,check=True)
assert r.stdout.strip()=='PASS shared reactor loop owns SQLite completion, cancellation and shutdown'
(out.with_suffix('.stdout')).write_text(r.stdout)
(out.with_suffix('.json')).write_text(json.dumps({'status':'passed','stdout':r.stdout,'checks':['standalone behavior retained separately','external loop is the only pump','copied insert/read result','completion wakeups on owner loop','cancelled delivery released before native completion','failed second owner cannot close active database','host loop survives database close'],'sourceSha256':hashlib.sha256((ROOT/'extensions/db/tests/reactor/SharedLoop.goose').read_bytes()).hexdigest(),'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n')
print(r.stdout,end='')
