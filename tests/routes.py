"""Black-box file discovery, generated native dispatch and incremental page builds."""
from html import unescape
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
checks = []
def check(name, condition=True):
    assert condition, name
    checks.append({'name': name, 'passed': True})
    print('PASS routing:', name)

with tempfile.TemporaryDirectory(prefix='route-fixture-', dir=ROOT/'build') as temp:
    base = Path(temp)
    routes, output, public = [base/name for name in ('routes','output','public')]
    routes.mkdir(); public.mkdir()
    shared = base/'components.gsx'
    shared.write_text('fn Shared() { return (<strong>Shared navigation</strong>); }\n')
    static = 'fn Page() { return (<div><Shared /><p>Static docs</p></div>); }\n'
    counter = 'fn Page() { signal count=0; return (<button onClick={() => count++}>{count}</button>); }\n'
    def put(name, content):
        path = routes/name; path.parent.mkdir(parents=True, exist_ok=True); path.write_text(content)
        return path
    put('index.gsx',counter)
    docs = put('docs/index.gsx',static.replace('<Shared />', '<Title>{'+json.dumps('Docs & <safe>')+'}</Title><Shared />'))
    put('(guides)/docs/advanced.gsx',static)
    put('notes.txt','not a route')
    put('.private.gsx','not valid code')

    def scan(ok=True, emit=False):
        result = subprocess.run([str(ROOT/'scripts/gsroutes'),str(routes),str(output),str(public),
                                 *(['--emit'] if emit else [])], cwd=ROOT, text=True,capture_output=True)
        assert (result.returncode == 0) == ok, result.stdout+result.stderr
        return result
    scan()
    plan = json.loads((output/'plan.json').read_text())['routes']
    check('nested index files and route groups generate deterministic URL paths',
          [p['path'] for p in plan] == ['/','/docs','/docs/advanced'])
    check('discovery provides a default title before page metadata is compiled', plan[1]['title']=='Gandr / docs')
    ids = {p['path']:p['module'] for p in plan}
    collision = put('docs.gsx',static)
    scan()
    layout_plan=json.loads((output/'plan.json').read_text())['routes']
    check('matching file and folder discover a layout branch rather than a competing leaf',
          next(r for r in layout_plan if r['path']=='/docs')['layouts']==[str(collision)] and len(layout_plan)==3)
    collision.unlink()
    collision = put('(other)/docs/index.gsx',static)
    check('route group collisions fail explicitly', 'duplicate URL' in scan(False).stderr)
    collision.unlink()
    for name in ['[id].gsx','[...path].gsx','[[page]].gsx','_layout.gsx']:
        unsupported=put(name,static)
        assert 'unsupported route filename' in scan(False).stderr
        unsupported.unlink()
    check('dynamic, catch-all, optional and reserved layout patterns fail explicitly')
    invalid=put('bad route.gsx',static)
    check('unrepresentable URL names fail before code generation', 'unsupported route filename' in scan(False).stderr)
    invalid.unlink()
    obsolete=put('docs/index.meta.json',json.dumps({'title':'Stale sidecar'}))
    check('obsolete JSON sidecars fail with a GSX migration diagnostic', 'use Title/Meta' in scan(False).stderr)
    obsolete.unlink()

    def build():
        result=subprocess.run(['python3',str(ROOT/'scripts/build-site.py'), '--routes',str(routes),
                               '--shared',str(shared),'--out',str(output),'--public',str(public)],
                              cwd=ROOT,capture_output=True,text=True)
        assert result.returncode==0,result.stdout+result.stderr
        return json.loads((output/'build-report.json').read_text())
    report=build()
    manifest=json.loads((output/'manifest.json').read_text())['routes']
    check('route metadata comes from the compiled GSX page', next(p for p in manifest if p['path']=='/docs')['title']=='Docs & <safe>')
    check('generated dispatch records which pages need client activation',
          [p['path'] for p in manifest if p['interactive']]==['/'])
    check('static pages produce no browser Wasm and interactive pages get their own module',
          sorted(p.name for p in public.glob('*.wasm'))==[ids['/']+'.wasm'])
    before={p:p.stat().st_mtime_ns for p in public.glob('*.wasm')}
    report=build()
    check('unchanged pages reuse verified artifacts without rewriting Wasm',
          report['built']==[] and len(report['reused'])==3 and
          all(p.stat().st_mtime_ns==stamp for p,stamp in before.items()))
    about=put('about.gsx',counter)
    report=build()
    check('adding a page builds that page and preserves existing page identities',
          report['built']==['/about'] and
          all(p['module']==ids[p['path']] for p in json.loads((output/'manifest.json').read_text())['routes'] if p['path'] in ids))
    interactive=[p for p in json.loads((output/'manifest.json').read_text())['routes'] if p['interactive']]
    check('separate interactive pages each receive a generated Wasm asset',
          [p['path'] for p in interactive]==['/','/about'] and
          all((public/(p['module']+'.wasm')).read_bytes()[:4]==b'\0asm' for p in interactive))
    about.write_text(counter.replace('count=0','count=7'))
    report=build()
    check('editing one page rebuilds only that page', report['built']==['/about'] and len(report['reused'])==3)
    shared.write_text(shared.read_text().replace('Shared navigation','Updated navigation'))
    report=build()
    check('shared component changes invalidate every including page', len(report['built'])==4)
    docs.write_text(docs.read_text().replace('Docs & <safe>', 'Revised docs & <safe>'))
    report=build()
    check('editing in-component metadata rebuilds only its page', report['built']==['/docs'])
    about.unlink(); report=build()
    check('removing a route removes it from dispatch despite old build artifacts',
          report['built']==[] and len(json.loads((output/'manifest.json').read_text())['routes'])==3)
    asset=public/(ids['/']+'.wasm')
    asset.write_bytes(b'corrupt output')
    report=build()
    check('artifact corruption causes the affected page to rebuild', report['built']==['/'] and asset.read_bytes()[:4]==b'\0asm')

    runner=base/'main.goose'
    runner.write_text('''import std;
import os;
import routes from "./output";
fn main() {
    let argv=args(); let id=page_routes::find(argv[1]); print(id);
    if id>=0 {
        var html:u8[>..]=[]; var image:u8[>..]=[];
        page_routes::html(id,html,image); print(html); print(image.len);
        print(page_routes::title(id)); print(page_routes::wasm(id));
        var head:u8[>..]=[]; page_routes::head(id,head); print(head);
    }
}
''')
    binary=base/'native'
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(binary),str(runner)],cwd=ROOT,check=True)
    def request(path):
        return subprocess.check_output([str(binary),path],cwd=ROOT,text=True).splitlines()
    for target in ['/docs','/docs/','/docs?tab=signals','/%64ocs','/docs/advanced']:
        result=request(target)
        assert result[0]!='-1' and 'Updated navigation' in unescape(result[1]) and result[2]=='0'
    check('native generated routes normalize queries, unreserved encoding and trailing slashes')
    check('native route metadata and static output remain distinct from client activation',
          request('/docs')[3]=='Revised docs & <safe>' and request('/docs')[4]=='' and request('/docs')[5]=='<title>Revised docs &amp; &lt;safe&gt;</title>')
    home=request('/')
    check('native interactive route emits its own nonempty state image and Wasm URL',
          int(home[2])>0 and home[4]=='/_pages/'+ids['/']+'.wasm')
    check('routes without Title receive a generated document-head fallback', home[5]=='<title>Gandr / Home</title>')
    for target in ['/about','/missing','//docs','/docs//','/docs/../docs','/%2e%2e/docs',
                   '/docs/%2F','/docs/%5c','/docs/%00','/docs/%','/docs/%xy','/docs/#fragment']:
        assert request(target)==['-1'], target
    check('unknown/deleted routes and malformed, separator or traversal encodings do not match')

report_path=ROOT/'build/routing-review/route-checks.json';report_path.parent.mkdir(parents=True,exist_ok=True)
report_path.write_text(json.dumps({'checks':checks},indent=2)+'\n')
print(f'{len(checks)} routing checks passed.')
