#!/usr/bin/env python3
"""Compare real serial/parallel GSX+Wasm page builds, caches and failed publication."""
from pathlib import Path
import hashlib
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT/'build/example-includes-dec17'
REPORT.mkdir(parents=True, exist_ok=True)
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
with tempfile.TemporaryDirectory(prefix='parallel-site-', dir=ROOT/'build') as raw:
    project=Path(raw);routes=project/'routes';routes.mkdir()
    shared=project/'components.gsx';shared.write_text('fn Shared() { return <small>shared</small>; }\n')
    for i in range(6):
        (routes/f'page{i}.gsx').write_text('fn Page() { signal count = '+str(i)+'; return <><Shared /><button onClick={() => count++}>{count}</button></>; }\n')
    out=project/'generated';public=project/'public'
    command=[sys.executable,'scripts/build-site.py','--routes',str(routes),'--shared',str(shared),
             '--out',str(out),'--public',str(public)]
    def build(jobs, good=True):
        t=time.monotonic();result=subprocess.run([*command,'--jobs',str(jobs)],cwd=ROOT,capture_output=True,text=True)
        assert (result.returncode==0)==good,result.stdout+result.stderr
        return time.monotonic()-t
    serial=build(1)
    def artifacts():
        return {str(p.relative_to(project)):sha(p) for folder in (out,public) for p in folder.rglob('*')
                if p.is_file() and p.name not in {'build.log','build-report.json'}}
    before=artifacts()
    for p in out.glob('*/build-cache.json'):p.unlink()
    parallel=build(4)
    assert artifacts()==before, 'Serial and parallel artifacts differ'
    report=json.loads((out/'build-report.json').read_text())
    assert report['built']==[f'/page{i}' for i in range(6)] and report['jobs']==4,report
    build(4);warm=json.loads((out/'build-report.json').read_text())
    assert warm['built']==[] and len(warm['reused'])==6,warm
    old_manifest=(out/'manifest.json').read_bytes();old_report=(out/'build-report.json').read_bytes()
    (routes/'page0.gsx').write_text('fn Page() { return <p>broken; }')
    build(4,False)
    assert (out/'manifest.json').read_bytes()==old_manifest
    assert (out/'build-report.json').read_bytes()==old_report
    invalid=subprocess.run([*command,'--jobs','0'],cwd=ROOT,capture_output=True)
    assert invalid.returncode!=0
    # Exercise actual owned-process cancellation with a failing peer and a
    # long-lived child, without depending on compiler timing to hit that race.
    spec=importlib.util.spec_from_file_location('page_jobs',ROOT/'website/buildtools/page_jobs.py')
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    jobs=module.PageJobs(2,ROOT,os.environ.copy());ready=project/'ready'
    slow="import pathlib,time;pathlib.Path("+repr(str(ready))+").write_text('ready');time.sleep(30)"
    fail="import pathlib,time,sys;p=pathlib.Path("+repr(str(ready))+");\nwhile not p.exists():time.sleep(.01)\nsys.exit(7)"
    def task(code):
        with (project/('slow.log' if code==slow else 'fail.log')).open('wb') as log:
            jobs.run([sys.executable,'-c',code],log)
    t=time.monotonic()
    try: jobs.map(task,[slow,fail]);raise AssertionError('Expected failed child')
    except subprocess.CalledProcessError:pass
    assert time.monotonic()-t<6 and jobs.stopped and not jobs.processes
    result={'passed':True,'pages':6,'serialSeconds':serial,'parallelSeconds':parallel,
            'exactArtifactHashes':before,'orderedPublication':True,'warmReuse':6,
            'failureRetainsManifestAndReport':True,'ownedProcessCancellation':True,
            'fullSuiteRun':False,'listenersStarted':False}
    (REPORT/'parallel-proof.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS real serial/parallel page artifacts, reuse, publication failure and process cancellation')
