#!/usr/bin/env python3
"""Real route-layout compilation, native state, discovery and build invalidation."""
from pathlib import Path
import json,subprocess,os,hashlib,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/route-layouts-review';OUT.mkdir(exist_ok=True);checks=[]
def run(cmd,**kwargs):return subprocess.run([str(x) for x in cmd],cwd=ROOT,check=True,**kwargs)
def check(name,condition=True):assert condition,name;checks.append(name);print('PASS',name,flush=True)
page=ROOT/'website/routes/demos/route-layouts/details/(details).gsx'
layouts=[ROOT/'website/routes/demos/route-layouts.gsx',ROOT/'website/routes/demos/route-layouts/details.gsx']
out=OUT/'model';args=[ROOT/'scripts/gsxc',page,'--root','Page','--namespace','route_layout_test','--out',out]
for layout in layouts:args.extend(['--layout',layout])
run(args)
manifest=json.loads((out/'manifest.json').read_text());check('two matched layouts compose through the required Children protocol',manifest['routeLayouts']==1 and manifest['layoutCount']==2 and manifest['childrenSlots']==1)
check('layout and page locals retain separate reactive identities',len(manifest['fields'])==3 and len(manifest['events'])==3)
fixture=out/'fixture.goose';fixture.write_text('''import std;
import os;
import route_layout_test;
namespace model=route_layout_test;
fn main(){let argv=args();var s=model::initial();for i in argv.len{if i<3{continue;}let event,ok=parse_int(argv[i]);assert(ok);model::apply(s,event as i32);}var image:model::State[1]=[s];assert(model::valid(s));assert(write_file(argv[1],to_bytes(image)));var html:u8[>..]=[];model::head(html);model::html(html,s);assert(write_file(argv[2],html));}
''')
run([ROOT/'scripts/goose','build','--debug','-o',out/'fixture',fixture])
for index,events in enumerate([[],[2],[2,0],[2,0,1],[2,0,1,2]]):run([out/'fixture',out/('state'+str(index)+'.bin'),out/('state'+str(index)+'.html'),*events])
html=(out/'state0.html').read_text();check('native HTML is outer then inner then page, with page head overriding layout defaults',html.index('Outer count')<html.index('Nested count')<html.index('Page count') and '<title>Nested page / Gandr</title>' in html and '<Layout' not in html)
client=(out/'client.goose').read_text(); assert 'fn main() {}' in client
(out/'client.goose').write_text(client.replace('fn main() {}','extern fn host_test_state_frame(bytes:const u8[:]);\nexport fn test_capture_state(){var frame=to_bytes(image);host_test_state_frame(frame);}\nfn main() {}'))
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';run([tool/'bin/goosew',out/'client.goose','--stdlib',tool/'stdlib-web','-O2','-o',out/'client.wasm'])
run(['node','tests/route_layouts.mjs']);check('native/Wasm completed resumption and independent layout/page writes agree')
with tempfile.TemporaryDirectory(prefix='route-layout-fixture-',dir=ROOT/'build') as scratch:
 base=Path(scratch);routes=base/'routes';routes.mkdir();shared=base/'components.gsx';shared.write_text('fn Shared(){return <strong>Shared</strong>;}\n');output=base/'output';public=base/'public'
 def put(name,text):p=routes/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text);return p
 outer=put('blog.gsx','fn Layout(children:Children){signal count=0;return <main><Shared/><button onClick={()=>count++}>{count}</button>{children}</main>;}')
 leaf=put('blog/(blog).gsx','fn Page(){signal count=10;return <p>{count}</p>;}')
 inner=put('blog/details.gsx','fn Layout(children:Children){return <section>{children}</section>;}')
 details=put('blog/details/(details).gsx','fn Page(){return <p>Details</p>;}')
 put('other.gsx','fn Page(){return <p>Other</p>;}')
 def build():
  run(['python3','scripts/build-site.py','--routes',routes,'--shared',shared,'--out',output,'--public',public],stdout=subprocess.DEVNULL)
  return json.loads((output/'build-report.json').read_text())
 build();plan=json.loads((output/'manifest.json').read_text())['routes'];check('matching sibling files are layout branches and named indexes supply their URLs',[r['path'] for r in plan]==['/blog','/blog/details','/other'])
 check('nested layout provenance is outer to inner',plan[1]['layouts']==[str(outer),str(inner)] and plan[0]['layouts']==[str(outer)])
 wasm=list(public.glob('*.wasm'));times={p:p.stat().st_mtime_ns for p in wasm};check('unchanged page/layout builds reuse verified Wasm',build()['built']==[] and all(p.stat().st_mtime_ns==t for p,t in times.items()))
 leaf.write_text(leaf.read_text().replace('10','11'));check('leaf-only edit rebuilds only that page',build()['built']==['/blog'])
 inner.write_text(inner.read_text().replace('<section>','<article>').replace('</section>','</article>'));check('nested layout edit invalidates only descendants',build()['built']==['/blog/details'])
 outer.write_text(outer.read_text().replace('count=0','count=1'));check('outer layout edit rebuilds its subtree, not unrelated routes',build()['built']==['/blog','/blog/details'])
 meta=put('blog/articles.gsx','struct ArticleMeta {title:string}\nfn Layout(children:Children,page:ArticleMeta){return <article><h1>{page.title}</h1>{children}</article>;}')
 put('blog/articles/intro.md','---\ntitle: Markdown inside a reactive wrapper\n---\n\nBody.\n');build();md_route=next(r for r in json.loads((output/'manifest.json').read_text())['routes'] if r['path']=='/blog/articles/intro');compiled=json.loads((output/md_route['module']/'manifest.json').read_text());check('reactive GSX wrapper composes around typed Markdown frontmatter layout',compiled['routeLayouts']==1 and len(compiled['events'])==1)
 # Required slot validation is the existing ordinary composition contract.
 for label,text,message in [('drop','fn Layout(children:Children){return <p/>;}','must be placed exactly once'),('duplicate','fn Layout(children:Children){return <main>{children}{children}</main>;}','may be placed only once'),('metadata','struct Meta {title:string}\nfn Layout(children:Children,page:Meta){return <main>{children}</main>;}','metadata page parameters require a Markdown leaf')]:
  file=base/(label+'.gsx');file.write_text(text)
  p=subprocess.run([str(ROOT/'scripts/gsxc'),str(leaf),'--layout',str(file),'--root','Page','--out',str(base/label)],cwd=ROOT,capture_output=True,text=True)
  (OUT/(label+'.log')).write_text(p.stdout+p.stderr);check(label+' layout rejects with actionable contract diagnostic',p.returncode!=0 and message in p.stderr)
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n');print(len(checks),'route-layout checks passed')
