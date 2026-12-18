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
code=['import syntax from "../../packages/highlight";\nimport std;\nfn main() {\n']
for i,(_,source,mapping,_,_) in enumerate(cases):
 code.append(' { var out:u8[>..]=[]; var names:u8[>..]=[]; syntax::declaration_names(names,'+q(source)+'); syntax::code_links_with_sources(out,'+q(source)+',syntax::GSX,'+q(source)+',"/source/local",[],"/source/components","local-",'+q(mapping)+'); print("START'+str(i)+'\\n",out,"\\nEND'+str(i)+'"); print("NAMES'+str(i)+'\\n",names,"DONE'+str(i)+'"); }\n')
code.append('}\n');fixture=build/'main.goose';fixture.write_text(''.join(code))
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
print('PASS Source lexer:',len(cases),'native link/declaration cases; exact source bytes preserved')
