#!/usr/bin/env python3
"""An incomplete producer generation must not replace the built native host."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
ROOT=Path(__file__).resolve().parents[1]
project=ROOT/'build/website-source';out=ROOT/'build/native-build-optimization';out.mkdir(parents=True,exist_ok=True)
marker=project/'source-generation';original=marker.read_bytes();native=project/'build/gandr/native'
before=hashlib.sha256(native.read_bytes()).hexdigest()
try:
    marker.write_bytes(b'pending\n')
    env=os.environ|json.loads((ROOT/'build/packages/db/dependencies.json').read_text())['environment']
    result=subprocess.run([str(ROOT/'build/tool-dist/gandr'),'build',str(project)],cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    (out/'generation-pending.log').write_bytes(result.stdout)
    assert result.returncode!=0
    assert b'source generation is incomplete' in result.stdout,result.stdout[-2000:]
    assert hashlib.sha256(native.read_bytes()).hexdigest()==before
    (out/'generation-guard.json').write_text(json.dumps({'pendingRejected':True,'nativeUnchanged':True,'exit':result.returncode},indent=2)+'\n')
    print('PASS pending source generation preserves built host')
finally:
    marker.write_bytes(original)
