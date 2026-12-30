"""One real extraction stage: doit skips, registry changes and failure recovery."""
from pathlib import Path
import hashlib
import json
import os
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'website'))
from buildtools.source_project import ROOT, write_changed
from buildtools.generation_tasks import documentation
from generate import extract_documentation

with tempfile.TemporaryDirectory(dir=ROOT/'build') as temporary:
    folder=Path(temporary); out=folder/'extracted'; target=folder/'published'
    source=folder/'sample.gsx'; source.write_text('fn App() { return <p>first</p>; }\n')
    registry=folder/'examples.json'
    entry={'id':'one','mode':'compile','file':str(source),'root':'App','component':'DocOne','preview':True}
    registry.write_text(json.dumps({'version':1,'files':[],'inline':[],'snippets':[entry]}))
    calls=[]; timings=[]
    def extract():
        calls.append('extract')
        extract_documentation(registry=registry,out=out,target=target)
    def prepare(action=extract):
        start=time.monotonic()
        executed=documentation(ROOT,action,registry=registry,out=out,target=target)
        timings.append({'executed':executed,'ms':(time.monotonic()-start)*1000})
        return executed
    assert prepare()
    snippets=target/'snippets.gsx'; before=(snippets.read_bytes(),snippets.stat().st_mtime_ns)
    assert not prepare() and len(calls)==1
    unrelated=folder/'unregistered.md'; unrelated.write_text('unrelated prose')
    assert not prepare() and (snippets.read_bytes(),snippets.stat().st_mtime_ns)==before
    # Atomic save with restored mtime must still invalidate the task.
    stamp=source.stat(); write_changed(source,b'fn App() { return <p>second</p>; }\n')
    os.utime(source,ns=(stamp.st_atime_ns,stamp.st_mtime_ns))
    assert prepare() and not prepare()
    assert json.loads((out/'plan.json').read_text())['cases'][0]['sourceSha256']==hashlib.sha256(source.read_bytes()).hexdigest()
    (target/'previews/one.gsx').unlink()
    assert prepare(), 'missing preview must regenerate'
    entry['preview']=False; registry.write_text(json.dumps({'version':1,'files':[],'inline':[],'snippets':[entry]}))
    assert prepare() and not (target/'previews/one.gsx').exists()
    # A concurrent edit must not establish a reusable successful task record.
    write_changed(source,b'fn App() { return <p>third</p>; }\n')
    def racing():
        extract()
        write_changed(source,b'fn App() { return <p>fourth</p>; }\n')
    try:prepare(racing)
    except ValueError as error:assert 'preparation failed' in str(error)
    else:raise AssertionError('concurrent edit was accepted')
    assert prepare() and not prepare()
    assert json.loads((out/'plan.json').read_text())['cases'][0]['sourceSha256']==hashlib.sha256(source.read_bytes()).hexdigest()
    before=(snippets.read_bytes(),snippets.stat().st_mtime_ns)
    registry.write_text('{}')
    try:prepare()
    except ValueError as error:assert 'Invalid documentation registry' in str(error)
    else:raise AssertionError('invalid registry was accepted')
    assert (snippets.read_bytes(),snippets.stat().st_mtime_ns)==before
    report={'checks':['first extraction','warm/unregistered skip with stable outputs','restored-mtime atomic save',
                      'missing preview','registry preview removal','concurrent edit rejection and recovery','invalid registry retains output'],
            'timings':timings,'scope':'real source extraction only; no verification plan execution/page compilation',
            'quietMachine':False}
    (ROOT/'build/native-build-optimization/doit-documentation-proof.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS doit documentation extraction, dependency skips and failure recovery')
