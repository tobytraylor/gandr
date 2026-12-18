#!/usr/bin/env python3
"""Serve the common-build website bundle from an unrelated working directory."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import socket
import subprocess
import time
import urllib.request
ROOT=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--bundle',type=Path,default=ROOT/'build/native-build-optimization/dist');args=parser.parse_args()
bundle=args.bundle.resolve();assert bundle.is_relative_to(ROOT/'build')
manifest=json.loads((bundle/'manifest.json').read_text())
assert manifest['compiler']=='normal gandr build'
for name,expected in manifest['files'].items():assert hashlib.sha256((bundle/name).read_bytes()).hexdigest()==expected,name
with socket.socket() as connection:
    assert connection.connect_ex(('127.0.0.1',5590))!=0,'5590 occupied; refusing to replace another listener'
out=ROOT/'build/native-build-optimization';checks=[]
with (out/'bundle-server.log').open('wb') as log:
    child=subprocess.Popen([str(bundle/'run'),'5590'],cwd='/tmp',stdout=log,stderr=log)
try:
    deadline=time.monotonic()+30
    while True:
        if child.poll() is not None:raise AssertionError('Bundle exited; see bundle-server.log')
        try:
            urllib.request.urlopen('http://127.0.0.1:5590/health',timeout=1).close();break
        except OSError:
            if time.monotonic()>deadline:raise
            time.sleep(.1)
    for path in ['/','/learn','/reference/signal','/features','/roadmap','/benchmarks','/site.css','/source/page/reference/signal','/source/components','/demos/counter']:
        with urllib.request.urlopen('http://127.0.0.1:5590'+path,timeout=8) as response:
            data=response.read();assert response.status==200 and data
            checks.append({'path':path,'status':response.status,'bytes':len(data)})
        if path=='/':
            for address in set(re.findall(rb'(?:src|data-wasm)="([^"\n]+\.wasm)"',data)):
                with urllib.request.urlopen('http://127.0.0.1:5590'+address.decode(),timeout=5) as wasm:assert wasm.read(4)==b'\0asm'
    (out/'bundle-proof.json').write_text(json.dumps({'checks':checks,'filesVerified':len(manifest['files']),'launchCwd':'/tmp','compiler':'normal gandr build','fullSuiteRun':False},indent=2)+'\n')
    print('PASS',len(checks),'relocated bundle HTTP checks;',len(manifest['files']),'file hashes verified')
finally:
    child.terminate()
    try:child.wait(timeout=5)
    except subprocess.TimeoutExpired:child.kill();child.wait()
