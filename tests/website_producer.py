#!/usr/bin/env python3
"""Authored Markdown -> source producer -> native compiler -> served page proof."""
from pathlib import Path
import hashlib
import json
import time
import urllib.request
ROOT=Path(__file__).resolve().parents[1]
project=ROOT/'build/website-source'
owner=json.loads((ROOT/'build/website-dev/coordinator.json').read_text())
assert owner['port']==5590 and Path(owner['project']).resolve()==project.resolve()
origin='http://127.0.0.1:5590'
def get(path):
    with urllib.request.urlopen(origin+path,timeout=3) as response:return response.read()
def until(predicate,label):
    deadline=time.monotonic()+180
    while time.monotonic()<deadline:
        try:
            if predicate():return
        except OSError:pass
        time.sleep(.1)
    raise AssertionError('Timeout: '+label)
until(lambda:bool(get('/__gandr_dev/build-revision')),'native startup')
source=ROOT/'docs/reference/signal.md'
original=source.read_bytes()
assert (project/'docs/reference/signal.md').read_bytes()==original
marker=b'An authored document passed through the source producer and normal compiler.'
changed=original+b'\n'+marker+b'\n'
previous=get('/__gandr_dev/build-revision')
checks=[]
try:
    source.write_bytes(changed)
    until(lambda:marker in get('/reference/signal'),'authored edit served')
    assert (project/'docs/reference/signal.md').read_bytes()==changed
    assert get('/__gandr_dev/build-revision')!=previous
    assert marker in get('/source/page/reference/signal')
    checks+=['authored Markdown copied exactly','normal native watcher publishes new revision','updated HTML and Source served']
finally:
    current=source.read_bytes()
    if current==changed:source.write_bytes(original)
    elif current!=original:raise RuntimeError('Concurrent authored edit preserved; manual review required')
until(lambda:(project/'docs/reference/signal.md').read_bytes()==original and marker not in get('/reference/signal'),'restored original source')
checks.append('original authored document and served page restored')
report={'checks':checks,'sourceSha256':hashlib.sha256(original).hexdigest(),'compiler':'normal gandr dev --watch','pagesCompiledByProducer':0,'fullSuiteRun':False}
(ROOT/'build/native-build-optimization/producer-proof.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS',len(checks),'producer/native compiler checks')
