#!/usr/bin/env python3
"""Focused source-view/render and alias check for grouped learning examples."""
from pathlib import Path
import json
import os
import re
import subprocess
import sys
from html.parser import HTMLParser

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/example-consolidation';OUT.mkdir(parents=True,exist_ok=True)
manifest=json.loads((ROOT/'build/site-examples/manifest.json').read_text())['examples']
parents={e['chapter'] for e in manifest if e.get('chapter')}
assert len(parents)==6
supporting=[e for e in manifest if e.get('chapter')]
assert len(supporting)==25
registry=json.loads((ROOT/'website/learn/examples.json').read_text())
support_ids={'catalog:'+e['path'].rsplit('/',1)[-1] for e in supporting}
assert all(v['id'] not in support_ids for lesson in registry['lessons'].values() for v in lesson['examples'])
for parent in parents:assert 'catalog:'+parent in registry['examples']
navigation=(ROOT/'build/site-examples/modules/navigation.gsx').read_text()
for e in supporting:assert 'href="'+e['path']+'"' not in navigation
by_slug={e['path'].rsplit('/',1)[-1]:e for e in manifest}
# The dependency declaration test checks exact module hashes. Here compile
# only the six actual owner components together as a private code-view proof.
selected=[]
for parent in sorted(parents):
 wrapper=ROOT/'website/routes/learn/examples'/f'{parent}.gsx'
 selected.append(re.search(r'<(Example\w+)',wrapper.read_text())[1])
source=OUT/'views.gsx'
source.write_text('fn App() { return (<>'+''.join('<'+s+' />' for s in selected)+'</>); }\n')
sys.path.insert(0,str(ROOT/'website/buildtools'))
from page_dependencies import select
shared=['website/components.gsx','build/doc-examples/snippets.gsx']
plan=select(ROOT,{'shared':shared,'routes':[{'path':'/private-review',
    'file':str(source),'symbols':selected}]})
includes=plan['routes'][0]['includes']
assert all((ROOT/item).is_file() for item in includes)
assert all(any(item.endswith(name+'.gsx') for name in selected) for item in includes)
command=[str(ROOT/'scripts/gsxc'),str(source),'--root','App','--namespace','chapter_views','--out',str(OUT/'generated')]
for item in shared+includes:command+=['--include',str(ROOT/item)]
subprocess.run(command,cwd=ROOT,check=True)
probe=OUT/'generated/probe.goose'
probe.write_text('''import std; import os; import chapter_views;
fn main() { var s=chapter_views::initial(); assert(chapter_views::valid(s)); var h:u8[>..]=[]; chapter_views::html(h,s); assert(write_file("'''+str(OUT/'render.html')+'''",h)); }
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'render'),str(probe)],cwd=ROOT,check=True)
subprocess.run([str(OUT/'render')],cwd=ROOT,check=True)
class Sources(HTMLParser):
 def __init__(self):super().__init__(convert_charrefs=True);self.depth=0;self.blocks=[];self.text=[];self.iframes=0;self.ids=set()
 def handle_starttag(self,tag,attrs):
  attrs=dict(attrs)
  if attrs.get('id'):self.ids.add(attrs['id'])
  if tag=='iframe':self.iframes+=1
  if tag=='pre':self.depth+=1;self.text=[]
 def handle_endtag(self,tag):
  if tag=='pre':self.blocks.append(''.join(self.text));self.depth-=1
 def handle_data(self,text):
  if self.depth:self.text.append(text)
parsed=Sources();parsed.feed((OUT/'render.html').read_text())
for entry in supporting:
 slug=entry['path'].rsplit('/',1)[-1];assert slug in parsed.ids,slug
 paths=[entry['project']+'/'+f['path'] for f in entry.get('projectFiles',[])] or [entry['source']]
 for path in paths:assert (ROOT/path).read_text() in parsed.blocks,path
assert parsed.iframes==sum(bool(by_slug[p]['preview']) for p in parents)
# Exercise the generated function used by the actual website request path.
checks=[]
for entry in supporting:
 for prefix in ('/learn/examples/','/source/page/learn/examples/'):
  old=prefix+entry['path'].rsplit('/',1)[-1];new=prefix+entry['chapter']
  checks.append('var p:u8[>..]=[];p.append('+json.dumps(old)+');example_sources::canonical_example(p);assert(p=='+json.dumps(new)+');')
alias=OUT/'alias.goose';alias.write_text('import std; import sha256 from "../../packages/compiler"; import example_sources from "'+os.path.relpath(ROOT/'build/site-examples/source-map',OUT)+'";\nfn main(){'+'\n'.join('{'+c+'}' for c in checks)+'\n}\n')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'aliases'),str(alias)],cwd=ROOT,check=True)
subprocess.run([str(OUT/'aliases')],cwd=ROOT,check=True)
# Static hosting preserves the same old URLs with tiny redirect artifacts.
sys.path.insert(0,str(ROOT/'website/cloudflare'))
from export import legacy_example_redirects, legacy_redirect_document
redirects=legacy_example_redirects(ROOT)
assert len(redirects)==2*len(supporting)
for entry in supporting:
 old=entry['path'];slug=old.rsplit('/',1)[-1]
 assert redirects[old]=='/learn/examples/'+entry['chapter']+'#'+slug
 assert redirects['/source/page'+old]=='/source/page/learn/examples/'+entry['chapter']
for target in redirects.values():
 body=legacy_redirect_document(target).decode()
 assert len(body)<1024 and '<meta http-equiv="refresh"' in body
 assert 'href="'+target+'"' in body
(OUT/'qualification.json').write_text(json.dumps({'passed':True,'supportingSections':len(supporting),'walkthroughs':len(parents),'exactSourceBlocks':len(parsed.blocks),'iframes':parsed.iframes,'legacyAliasChecks':len(checks),'staticRedirects':len(redirects),'fullSiteBuild':False,'browserClaim':False},indent=2)+'\n')
print('PASS six walkthroughs: exact supporting sources, primary previews only, and legacy alias routing')
