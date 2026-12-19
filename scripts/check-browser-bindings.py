#!/usr/bin/env python3
"""Generate bindings in Goose, compile the browser example, run CLI and browser checks."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import tempfile

root=Path(__file__).resolve().parents[1]
out=root/'build/browser_bindings'
command=[str(root/'scripts/gbind'),'--idl','bindings/idl/dom.idl','--idl','bindings/idl/fetch.idl','--select','bindings/browser.json','--out',str(out)]
pin=json.loads((root/'bindings/idl/upstream.json').read_text())
for source in pin['files']:assert hashlib.sha256((root/'bindings/idl'/source['file']).read_bytes()).hexdigest()==source['sha256']
subprocess.run(command,cwd=root,check=True)
files=['browser.goose','bindings.js','browser_runtime.goose','browser-host.js','manifest.json']
before={name:(out/name).read_bytes() for name in files}
subprocess.run(command,cwd=root,check=True)
assert all((out/name).read_bytes()==value for name,value in before.items())
cli=['repeat generation is byte-identical']
policy=json.loads((root/'bindings/browser.json').read_text())
cases=[
 ('unknown selection field',{'interface':'Node','member':'nodeType','kind':'get','imaginary':True}),
 ('unused narrowing',{'interface':'Document','member':'querySelector','kind':'call','arity':1,'narrow':{'5':'DOMString'}}),
 ('generated helper collision',{'interface':'Node','member':'nodeType','kind':'get','name':'Node'}),
 ('reserved alias',{'interface':'Node','member':'nodeType','kind':'get','name':'self'}),
 ('unknown member',{'interface':'Node','member':'madeUp','kind':'call','arity':0}),
 ('readonly setter',{'interface':'Event','member':'type','kind':'set'}),
 ('unsupported sequence',{'interface':'Element','member':'getAttributeNames','kind':'call','arity':0}),
 ('invalid union narrowing',{'interface':'Element','member':'setAttribute','kind':'call','arity':2,'narrow':{'1':'boolean'}}),
 ('unsupported union',{'interface':'Element','member':'setAttribute','kind':'call','arity':2}),
 ('missing required argument',{'interface':'Document','member':'querySelector','kind':'call','arity':0}),
 ('cleanup signature mismatch',{'interface':'EventTarget','member':'addEventListener','kind':'call','arity':2,'cleanup':'dispatchEvent'}),
]
with tempfile.TemporaryDirectory(prefix='goose-bindings-',dir='/tmp') as temporary:
 p=Path(temporary)/'selection.json'
 for label,binding in cases:
  p.write_text(json.dumps({**policy,'bindings':[binding]}))
  test=command.copy();test[test.index('--select')+1]=str(p)
  result=subprocess.run(test,cwd=root,text=True,capture_output=True)
  assert result.returncode!=0,(label,result.stdout,result.stderr)
  assert result.stderr and all((out/name).read_bytes()==value for name,value in before.items()),label
  cli.append(label+' rejects without replacing prior outputs')
 p.write_text(json.dumps({**policy,'bindings':[policy['bindings'][0],policy['bindings'][0]]}))
 test=command.copy();test[test.index('--select')+1]=str(p)
 assert subprocess.run(test,cwd=root,capture_output=True).returncode!=0
 assert all((out/name).read_bytes()==value for name,value in before.items())
 cli.append('duplicate names reject')
 bad=Path(temporary)/'invalid.idl'
 for label,text,selection in [
  ('malformed IDL','interface Broken {',policy),
  ('ambiguous overload','interface Extra { undefined f(); undefined f(long n); };',{**policy,'bindings':[{'interface':'Extra','member':'f','kind':'call','arity':0}]}),
 ]:
  bad.write_text(text);p.write_text(json.dumps(selection));test=command.copy();test[test.index('--select')+1]=str(p);test+=['--idl',str(bad)]
  result=subprocess.run(test,cwd=root,capture_output=True);assert result.returncode!=0,label
  assert all((out/name).read_bytes()==value for name,value in before.items()),label
  cli.append(label+' rejects without replacing outputs')
 p.write_text(json.dumps({**policy,'bindings':{}}));test=command.copy();test[test.index('--select')+1]=str(p)
 assert subprocess.run(test,cwd=root,capture_output=True).returncode!=0
 assert all((out/name).read_bytes()==value for name,value in before.items())
 cli.append('non-array selection rejects')
shutil.copy2(root/'bindings/examples/dom.goose',out/'example.goose')
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(out/'example.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'example.wasm')],cwd=root,check=True)
numeric=out/'numeric'
subprocess.run([str(root/'scripts/gbind'),'--idl','bindings/tests/numeric.idl','--select','bindings/tests/numeric.json','--out',str(numeric)],cwd=root,check=True)
shutil.copy2(root/'bindings/tests/numeric.goose',numeric/'example.goose')
subprocess.run([str(tool/'bin/goosew'),str(numeric/'example.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(numeric/'example.wasm')],cwd=root,check=True)
(out/'cli-checks.json').write_text(json.dumps(cli,indent=2)+'\n')
subprocess.run(['node','tests/browser-bindings.mjs'],cwd=root,check=True)
print('PASS',len(cli),'generator CLI checks')
