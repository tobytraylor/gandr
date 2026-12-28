#!/usr/bin/env python3
"""Exercise real source links/declarations and preserve exact source bytes."""
from pathlib import Path
import html
import json
import os
import re
import subprocess
ROOT = Path(__file__).resolve().parents[1]
build = ROOT / 'build/source-navigation-map'
build.mkdir(parents=True, exist_ok=True)
remote = 'Remote|/source/imported|file1-\n'
cases = [
 ('unique', 'fn Page() { return <Remote />; }', remote, '/source/imported#component-file1-Remote', ['Page']),
 ('ambiguous', 'fn Page() { return <Remote />; }', remote + 'Remote|/source/other|file2-\n', None, ['Page']),
 ('local', 'fn Remote() { return <p>local</p>; }\nfn Page() { return <Remote />; }', remote, '/source/local#component-local-Remote', ['Remote','Page']),
 ('comment', '/*\nfn Remote() {}\n*/\nfn Page() { return <Remote />; }', remote, '/source/imported#component-file1-Remote', ['Page']),
 ('triple', 'let docs = """\nnot "a definition"\nfn Remote() {}\n""";\nfn Page() { return <Remote />; }', remote, '/source/imported#component-file1-Remote', ['Page']),
 ('quoted', 'fn Page() { let text = "<Remote />"; return <p>text</p>; }', remote, None, ['Page']),
 ('child prose', "fn Before() { return <p>Gandr's source</p>; }\nfn Remote() { return <p>ok</p>; }\nfn Page() { return <Remote />; }", remote, '/source/local#component-local-Remote', ['Before','Remote','Page']),
 ('nested comment', '/* outer /* inner */\nfn Remote() {}\n*/\nfn Page() { return <Remote />; }', remote, '/source/imported#component-file1-Remote', ['Page']),
]
q=lambda value:json.dumps(value,ensure_ascii=False)
# Compile the actual website Source functions with a tiny captured-route host.
# This exercises static/watch/shared rendering without rebuilding the website.
server=(ROOT/'website/server.goose').read_text()
def source_function(name):
 start=server.index('fn '+name+'('); end=server.find('\nfn ',start+1)
 return server[start:] if end<0 else server[start:end]
files=['website/routes/source-check.gsx','website/layouts/source-check.gsx','website/site.css','website/components.gsx','website/routes/source-check.css']
sources=['fn Page() { return <Layout><Shared /></Layout>; }','fn Layout() { return <p>layout</p>; }','/* GLOBAL_CSS */ body { color: red; }','fn Shared() { return <span>shared</span>; }','/* LOCAL_CSS 🦆 */ p::before { content: "<&>"; }']
watched=json.dumps([{'file':file,'bytes':text} for file,text in zip(files,sources)],ensure_ascii=False)
(build/'page_routes.goose').write_text('namespace page_routes;\nimport std;\nfn source_count(id:i64)->i64{return 5;}\nfn source_file(id:i64,index:i64)->const u8[:]{\n'+''.join('if index=='+str(i)+' {return '+q(f)+';}\n' for i,f in enumerate(files))+'return "";}\n'+
 'fn source_bytes(id:i64,index:i64)->const u8[:]{\n'+''.join('if index=='+str(i)+' {return '+q(s)+';}\n' for i,s in enumerate(sources))+'return "";}\nfn stylesheet_count()->i64{return 1;}\nfn stylesheet_file(index:i64)->const u8[:]{return "website/site.css";}\nfn stylesheet_bytes(file:const u8[:])->const u8[:]{return '+q(sources[2])+';}\n')
(build/'feature_assets.goose').write_text('namespace feature_assets;\nimport std;\nfn listing_source(out:u8[>..]&){} fn roadmap_source(out:u8[>..]&){}\n')
(build/'dev_pages.goose').write_text('namespace dev_pages;\nimport std;\nfn page(path:const u8[:],h:u8[>..]&,body:u8[>..]&,image:u8[>..]&,wasm:u8[>..]&,sources:u8[>..]&)->bool{sources.append('+q(watched)+');return true;}\n')
code=['import syntax from "../../packages/highlight";\nimport std;\nimport json;\nimport page_routes;\nimport feature_assets;\nimport dev_pages;\n',
 'var components:u8[>..]=[];var source_css:u8[>..]=[];var source_css_current=false;\nfn head(out:u8[>..]&,title:const u8[:]){out.append("<html><body>");}\nfn generated_map(map:u8[>..]&){}\n']
for name in ('source_page','source_definitions','source_input_with_map','source_input','append_source_map','page_source_head','page_source_input','page_source','dev_source'):
 code.append(source_function(name)+'\n')
code.append('fn main() { components.append('+q(sources[3])+');\n')
for i,(_,source,mapping,_,_) in enumerate(cases):
 code.append(' { var out:u8[>..]=[]; var names:u8[>..]=[]; syntax::declaration_names(names,'+q(source)+'); syntax::code_links_with_sources(out,'+q(source)+',syntax::GSX,'+q(source)+',"/source/local",[],"/source/components","local-",'+q(mapping)+'); print("START'+str(i)+'\\n",out,"\\nEND'+str(i)+'"); print("NAMES'+str(i)+'\\n",names,"DONE'+str(i)+'"); }\n')
code.append(' { var out:u8[>..]=[];page_source(out,0,"/source-check");print("STATIC\\n",out,"\\nENDSTATIC");out.clear();assert(dev_source(out,"/source-check"));print("WATCH\\n",out,"\\nENDWATCH");out.clear();source_page(out,"website/components.gsx",components,syntax::GSX);print("SHARED\\n",out,"\\nENDSHARED"); }\n}\n');fixture=build/'main.goose';fixture.write_text(''.join(code))
result=subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(build/'native'),str(fixture)],cwd=ROOT,env={**os.environ,'GOOSE_HOME':str(ROOT/'.goose-home')},capture_output=True,text=True)
(build/'compile.log').write_text(result.stdout+result.stderr)
assert result.returncode==0,result.stdout+result.stderr
output=subprocess.run([str(build/'native')],check=True,capture_output=True,text=True).stdout
(build/'stdout.txt').write_text(output)
for i,(name,source,_,target,names) in enumerate(cases):
 rendered=output.split('START'+str(i)+'\n',1)[1].split('\nEND'+str(i),1)[0]
 links=re.findall(r'<a class="source-component-link" href="([^"]+)"',rendered)
 assert links==([] if target is None else [target]),(name,links,target)
 assert html.unescape(re.sub('<[^>]*>','',rendered))==source,name
 actual=output.split('NAMES'+str(i)+'\n',1)[1].split('DONE'+str(i),1)[0].splitlines()
 assert actual==names,(name,actual,names)
for kind in ('STATIC','WATCH','SHARED'):
 rendered=output.split(kind+'\n',1)[1].split('\nEND'+kind,1)[0]
 code_blocks=[html.unescape(re.sub('<[^>]*>','',block)) for block in re.findall(r'<pre><code>(.*?)</code></pre>',rendered,re.S)]
 assert code_blocks==([sources[3],sources[2]] if kind=='SHARED' else [sources[0],sources[1],sources[4]]),(kind,code_blocks)
 if kind!='SHARED':
  assert 'href="/source/components"' in rendered and 'Shared components and global CSS' in rendered,kind
  assert 'GLOBAL_CSS' not in rendered and 'fn Shared' not in html.unescape(re.sub('<[^>]*>','',rendered)),kind
  assert 'id="component-file1-Layout"' in rendered and 'href="/source/components#component-Shared"' in rendered,kind
print('PASS Source lexer:',len(cases),'native link/declaration cases; exact source bytes preserved')
print('PASS Source views: static/watch omit repeated shared bytes, keep page/layout/local CSS and stable anchors; shared view retains exact bytes')
