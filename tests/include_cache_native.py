#!/usr/bin/env python3
"""Real Goose planner/cache proof using isolated authored Markdown and imports."""
from pathlib import Path
import hashlib,json,os,subprocess,tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/include-cache-native';OUT.mkdir(parents=True,exist_ok=True)
PLANNER=OUT/'example-includes'
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(PLANNER),
                'website/buildtools/example_includes.goose'],cwd=ROOT,check=True,capture_output=True)
checks=[]
with tempfile.TemporaryDirectory(prefix='fixture-',dir=OUT) as raw:
    root=Path(raw);(root/'website/helpers').mkdir(parents=True);(root/'generated').mkdir()
    def put(name,body):
        p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(body);return p
    def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
    modules=[];aggregate=b''
    for name in ('One','Two'):
        p=put('generated/'+name+'.gsx',f'fn Example{name}() {{ return (<p>{name}</p>); }}\n')
        modules.append({'file':str(p),'sha256':sha(p),'symbols':['Example'+name]});aggregate+=p.read_bytes()
    combined=root/'generated/all.gsx';combined.write_bytes(aggregate)
    catalog=put('generated/modules.json',json.dumps({'version':1,'aggregate':str(combined),
        'aggregateSha256':sha(combined),'modules':modules}))
    card=put('website/helpers/card.gsx','fn Card() { return (<ExampleOne />); }\n')
    shared=put('website/shared.gsx','import .helpers.card;\nfn Bridge() { return (<Card />); }\n')
    a=put('website/a.md','# First\n<!-- gandr:example {"kind":"preview","ref":"Bridge"} -->\n\nFirst prose.\n')
    b=put('website/b.md','# Second\n<!-- gandr:example {"kind":"preview","ref":"Bridge"} -->\n\nSecond prose.\n')
    request=root/'request.json';output=root/'output.json';cache=root/'cache.json'
    def save_request(files):request.write_text(json.dumps({'shared':[str(shared)],'routes':[{'path':'/'+p.stem,'file':str(p),'layouts':[],'includes':[]} for p in files]}))
    save_request([a,b])
    def run(ok=True):
        result=subprocess.run(['python3',str(ROOT/'website/buildtools/include_cache.py'),
            '--root',str(root),'--planner',str(PLANNER),'--catalog',str(catalog),
            '--request',str(request),'--output',str(output),'--cache',str(cache)],cwd=root,capture_output=True,text=True)
        assert (result.returncode==0)==ok,result.stdout+result.stderr
        return json.loads(result.stdout) if ok else result
    assert run()=={'built':2,'reused':0,'routes':2};checks.append('real two-Markdown cold batch')
    assert run()=={'built':0,'reused':2,'routes':2};checks.append('unchanged cache hit')
    a.write_text(a.read_text()+'\nChanged prose.\n')
    assert run()=={'built':1,'reused':1,'routes':2};checks.append('one prose edit replans one route')
    fresh=root/'fresh.json'
    subprocess.run([str(PLANNER),str(catalog),str(request),str(fresh)],cwd=root,check=True,capture_output=True)
    assert json.loads(fresh.read_text())['routes']==json.loads(output.read_text())['routes'];checks.append('fresh and cached native selection agree')
    card.write_text('fn Card() { return (<ExampleTwo />); }\n')
    assert run()=={'built':2,'reused':0,'routes':2}
    value=json.loads(output.read_text());assert all(r['includes']==[modules[1]['file']] for r in value['routes'])
    assert any(Path(p['file'])==card and p['sha256']==sha(card) for p in value['inputs']);checks.append('actual shared transitive import invalidates and changes selection')
    record=json.loads(cache.read_text());record['routes']['/a']['includes']=[];cache.write_text(json.dumps(record))
    assert run()=={'built':1,'reused':1,'routes':2};checks.append('corrupted cached selection replanned')
    c=put('website/c.md','# Third\n');save_request([a,b,c])
    assert run()=={'built':1,'reused':2,'routes':3};checks.append('new route only replanned')
    c.unlink();save_request([a,b]);assert run()=={'built':0,'reused':2,'routes':2};checks.append('deleted route removed without replanning survivors')
    before=output.read_bytes();combined.write_bytes(aggregate+b'corruption')
    run(False);assert output.read_bytes()==before;checks.append('invalid aggregate retains previous output')
(OUT/'report.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False,'sourceEditsOutsideBuild':False},indent=2)+'\n')
print('PASS native include cache:',len(checks),'checks; real Markdown, imports, selective reuse and provenance')
