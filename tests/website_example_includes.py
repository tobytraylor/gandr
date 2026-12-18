#!/usr/bin/env python3
"""Source-backed module partition and transitive include selection for the website."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/example-includes-dec17';OUT.mkdir(parents=True,exist_ok=True)
index=ROOT/'build/site-examples/modules.json'
assert index.is_file(), 'Run scripts/gsexamples --bootstrap first'
catalog=json.loads(index.read_text());modules=catalog['modules']
combined=b'';symbols={}
for m in modules:
    body=(ROOT/m['file']).read_bytes();assert hashlib.sha256(body).hexdigest()==m['sha256']
    combined+=body
    for symbol in m['symbols']:
        assert symbol not in symbols;symbols[symbol]=m['file']
assert combined==(ROOT/catalog['aggregate']).read_bytes()
assert hashlib.sha256(combined).hexdigest()==catalog['aggregateSha256']
planner=ROOT/'build/example-includes'
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(planner),
                'website/buildtools/example_includes.goose'],cwd=ROOT,check=True,capture_output=True)
with tempfile.TemporaryDirectory(prefix='example-includes-',dir=ROOT/'build') as raw:
    folder=Path(raw)
    def write(name,body):
        p=folder/name;p.write_text(body);return str(p)
    bridge=write('bridge.gsx','fn Bridge() { return <ExampleCounterPlayer />; }\n')
    page=write('page.gsx','fn Page() { let text = "<ExampleEffectCleanupPlayer />"; return <Bridge />; }\n')
    md=write('page.md','''# Example
<!-- gandr:example {"kind":"preview","ref":"ExampleCounterPlayer"} -->
```gsx
:::example ExampleEffectCleanupPlayer
```
''')
    metadata=write('metadata.gsx','fn Page() { return <div data-example-player="ExampleCounterSource" />; }\n')
    unused=write('unused.gsx','fn Page() { return <p>ExampleEffectCleanupPlayer</p>; }\n')
    request=folder/'request.json';output=folder/'plan.json'
    request.write_text(json.dumps({'shared':[str(ROOT/'website/components.gsx'),str(ROOT/'build/doc-examples/snippets.gsx'),bridge],
                                  'routes':[{'path':'/gsx','file':page,'includes':[str(ROOT/'build/doc-examples/snippets.gsx')]},{'path':'/md','file':md},{'path':'/unused','file':unused},{'path':'/metadata','file':metadata}]}))
    command=[str(planner),str(index),str(request),str(output)]
    result=subprocess.run(command,cwd=ROOT,capture_output=True,text=True)
    assert result.returncode==0,result.stderr
    plan=json.loads(output.read_text());selected={r['path']:r['includes'] for r in plan['routes']}
    expected=[symbols['ExampleCounterPlayer']]
    assert selected['/gsx']==expected and selected['/md']==expected,selected
    assert selected['/unused']==[] and selected['/metadata']==expected,selected
    for item in plan['inputs']:
        assert hashlib.sha256((ROOT/item['file']).read_bytes()).hexdigest()==item['sha256']
    tampered=json.loads(index.read_text());tampered['modules'][0]['sha256']='0'*64
    bad=folder/'tampered.json';bad.write_text(json.dumps(tampered))
    rejected=subprocess.run([str(planner),str(bad),str(request),str(folder/'rejected.json')],cwd=ROOT,capture_output=True)
    assert rejected.returncode!=0 and not (folder/'rejected.json').exists()
    (OUT/'include-proof.json').write_text(json.dumps({'passed':True,'modules':len(modules),
        'symbols':len(symbols),'aggregateBytes':len(combined),'exactReconstruction':True,
        'sharedTransitiveReference':True,'markdownAnnotation':True,'stringsAndFencesIgnored':True,
        'tamperedModuleRejected':True,'fullSuiteRun':False},indent=2)+'\n')
print('PASS exact example partition, shared transitive references, Markdown selection and provenance')
