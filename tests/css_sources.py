#!/usr/bin/env python3
"""Hierarchical CSS discovery, shared exact snapshots and source-only cache edits."""
from pathlib import Path
import hashlib
import json
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/css_sources';OUT.mkdir(exist_ok=True)
checks=[]


def check(name,ok=True):
    assert ok,name
    checks.append(name);print('PASS CSS sources:',name,flush=True)


with tempfile.TemporaryDirectory(prefix='css-source-',dir=ROOT/'build') as scratch:
    base=Path(scratch);routes=base/'routes';routes.mkdir();public=base/'public';public.mkdir();out=base/'output'
    shared=base/'components.gsx';shared.write_text('fn Shared(){return(<strong>Shared</strong>);}\n')
    def put(name,text):
        file=base/name;file.parent.mkdir(parents=True,exist_ok=True);file.write_text(text);return file
    home=put('routes/index.gsx','fn Page(){signal count=0;return(<button onClick={() => count++}>{count}</button>);}\n')
    page='fn Page(){return(<p>Page</p>);}\n'
    put('routes/docs/(docs).gsx',page);put('routes/docs/topic.gsx',page);put('routes/other.gsx',page)
    put('routes/(guides)/guide.gsx',page)
    global_css=put('site.css','/* UNIQUE_GLOBAL_CSS <style> & 🦆 */\n:root { --ink: #123; }\n')
    root_css=put('routes/routes.css','main > p { color: var(--ink); }\n')
    local_css=put('routes/docs/theme.css','p { margin: 0; }\n')
    group_css=put('routes/(guides)/guide.css','strong { font-weight: 600; }\n')
    put('routes/docs/.private.css','secret marker');put('routes/empty/unused.css','aside { opacity: .8; }\n')
    def build():
        result=subprocess.run(['python3','scripts/build-site.py','--routes',str(routes),'--shared',str(shared),'--out',str(out),'--public',str(public)],cwd=ROOT,capture_output=True,text=True)
        assert result.returncode==0,result.stdout+result.stderr
        return json.loads((out/'manifest.json').read_text()),json.loads((out/'build-report.json').read_text())
    manifest,_=build();by_path={r['path']:r for r in manifest['routes']}
    check('index captures global and route-root CSS in outer-to-inner order',by_path['/']['stylesheets']==[str(global_css),str(root_css)])
    check('named index and nested pages capture every CSS ancestor without siblings',all(by_path[p]['stylesheets']==[str(global_css),str(root_css),str(local_css)] for p in ['/learn','/learn/topic']))
    check('pathless groups retain their physical CSS ancestry',by_path['/guide']['stylesheets']==[str(global_css),str(root_css),str(group_css)])
    check('hidden CSS is excluded and unrelated sibling styles do not enter the route',by_path['/other']['stylesheets']==[str(global_css),str(root_css)] and '.private.css' not in (out/'routes.goose').read_text())
    check('shared CSS bytes appear once in the generated source snapshot table',(out/'routes.goose').read_text().count('UNIQUE_GLOBAL_CSS')==1)
    runner=base/'main.goose';runner.write_text('''import std;
import os;
import json;
import routes from "./output";
fn main() {
    let argv=args();let id=page_routes::find(argv[1]);var out:u8[>..]=[];out.append("[");
    for i in page_routes::source_count(id) { if i>0 {out.append(",");} out.append("[");json::format_string(out,page_routes::source_file(id,i));out.append(",");json::format_string(out,page_routes::source_bytes(id,i));out.append("]"); }
    out.append("]");print(out);print(page_routes::has_site_css());print(page_routes::site_css().len);
}
''')
    native=base/'native'
    def link():
        subprocess.run(['scripts/goose','build','--debug','-o',str(native),str(runner)],cwd=ROOT,check=True,stdout=subprocess.PIPE)
    def sources(path):
        lines=subprocess.check_output([str(native),path],cwd=ROOT,text=True).splitlines()
        assert lines[-2:] == ['true',str(len(global_css.read_bytes()))]
        return json.loads(lines[0])
    link();captured=sources('/learn/topic');expected=[by_path['/learn/topic']['file'],*by_path['/learn/topic']['layouts'],*by_path['/learn/topic']['stylesheets']]
    check('native Source API returns exact UTF-8 page/CSS bytes and real filenames',captured==[[file,Path(file).read_text()] for file in expected])
    wasm={p:p.read_bytes() for p in public.glob('*.wasm')};stamps={p:p.stat().st_mtime_ns for p in wasm}
    saved=global_css.read_text();global_css.write_text(saved.replace('#123','#456'))
    old=json.loads(subprocess.check_output([str(native),'/learn/topic'],cwd=ROOT,text=True).splitlines()[0]);check('running build retains its captured CSS even when authoring changes',dict(old)[str(global_css)]==saved)
    manifest,report=build();link()
    check('CSS-only edits refresh snapshots without rebuilding page Wasm',not report['built'] and all(p.read_bytes()==v and p.stat().st_mtime_ns==stamps[p] for p,v in wasm.items()) and dict(sources('/learn/topic'))[str(global_css)]==global_css.read_text())
    added=put('routes/docs/extra.css','p::before { content: "extra"; }\n');manifest,report=build();link()
    check('adding CSS updates only relevant source lists without rebuilding pages',not report['built'] and str(added) in dict(sources('/learn/topic')) and str(added) not in dict(sources('/other')))
    local_css.unlink();manifest,report=build();link()
    check('removing CSS removes its snapshot association while page artifacts remain reusable',not report['built'] and str(local_css) not in dict(sources('/learn/topic')))
    global_css.write_text('');manifest,report=build();link()
    check('empty global CSS remains a present exact source rather than a missing asset',dict(sources('/'))[str(global_css)]=='' and not report['built'])
    # Save source-table evidence before the temporary fixture disappears.
    (OUT/'routes-snapshot.goose').write_bytes((out/'routes.goose').read_bytes())
    (OUT/'manifest.json').write_bytes((out/'manifest.json').read_bytes())

(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n')
print(len(checks),'CSS source checks passed')
