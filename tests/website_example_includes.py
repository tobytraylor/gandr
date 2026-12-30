#!/usr/bin/env python3
"""Source-backed module partition and transitive include selection for the website."""
from pathlib import Path
import hashlib
import json
import sys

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
    assert isinstance(m.get('requires',{}),dict), 'module metadata needs per-symbol requires'
assert combined==(ROOT/catalog['aggregate']).read_bytes()
assert hashlib.sha256(combined).hexdigest()==catalog['aggregateSha256']
sys.path.insert(0,str(ROOT/'website/buildtools'))
from page_dependencies import select, markdown_symbols

request={'shared':['website/components.gsx'],
         'optional':['build/doc-examples/snippets.gsx'],
         'routes':[
             {'path':'/gsx','file':'website/routes/index.gsx',
              'symbols':['ExampleCounterPlayer','ExampleEffectCleanupPlayer'],
              'dependencies':['website/components.gsx']},
             {'path':'/md','file':'docs/learn/first-component.md'},
             {'path':'/unused','file':'website/routes/index.gsx'},
             {'path':'/metadata','file':'website/routes/index.gsx',
              'symbols':['ExampleCounterSource']},
             {'path':'/main','file':'website/routes/index.gsx',
              'symbols':['ExampleCounter']},
         ]}
assert list(markdown_symbols('```gsx\n:::example Hidden\n```\n:::example Visible\n')) == ['Visible']
plan=select(ROOT,request)
assert plan['version']==1 and [r['path'] for r in plan['routes']]==['/gsx','/md','/unused','/metadata','/main']
selected={r['path']:r['includes'] for r in plan['routes']}
assert symbols['ExampleCounterPlayer'] in selected['/gsx']
assert symbols['ExampleEffectCleanupPlayer'] in selected['/gsx']
assert selected['/md']==['build/doc-examples/snippets.gsx'], selected['/md']
assert selected['/unused']==[]
assert symbols['ExampleCounterSource'] in selected['/metadata']
# A main walkthrough needs its chapter files/navigation; a Player does not.
main = next(row for row in modules if row['requires'].get('ExampleCounter'))
assert main['requires']['ExampleCounter'] and not main['requires']['ExampleCounterPlayer']
assert set(selected['/main'])=={symbols['ExampleCounter'],*main['requires']['ExampleCounter']}
assert selected['/metadata']==[symbols['ExampleCounterSource']]
for item in plan['inputs']:
    path=item['file']; assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest()==item['sha256']
(OUT/'include-proof.json').write_text(json.dumps({'passed':True,'modules':len(modules),
    'symbols':len(symbols),'aggregateBytes':len(combined),'exactReconstruction':True,
    'declaredTransitiveReference':True,'markdownAnnotation':True,'codeFencesIgnored':True,
    'fullSuiteRun':False},indent=2)+'\n')
print('PASS exact example partition, declared requirements, Markdown selection and provenance')
