#!/usr/bin/env python3
"""Actual stdio component outlines from compiler ASTs and unsaved source."""
from pathlib import Path
import hashlib,json,os,select,subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=Path(os.environ.get('GANDR_LSP_TEST_OUTPUT',str(ROOT/'build/lsp-symbols')));OUT.mkdir(parents=True,exist_ok=True)
tool=Path(os.environ.get('GANDR_LSP_TEST_TOOL',str(ROOT/'build/gsxc')))
if not os.environ.get('GANDR_LSP_TEST_TOOL'):subprocess.run([str(ROOT/'scripts/gsxc'),'--help'],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
command=[str(tool),'lsp' if tool.name=='gandr' else '--lsp']
checks=[];transcript=[]
with (OUT/'stderr.log').open('wb') as log:
 p=subprocess.Popen(command,cwd=OUT,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=log,bufsize=0)
 def send(method,params=None,ident=None):
  message={'jsonrpc':'2.0','method':method}
  if params is not None:message['params']=params
  if ident is not None:message['id']=ident
  data=json.dumps(message,ensure_ascii=False).encode();p.stdin.write(f'Content-Length: {len(data)}\r\n\r\n'.encode()+data);p.stdin.flush()
 def receive():
  assert select.select([p.stdout],[],[],8)[0],'LSP timeout'
  headers={}
  while True:
   line=p.stdout.readline();assert line,'LSP ended'
   if line in (b'\r\n',b'\n'):break
   key,value=line.decode().split(':',1);headers[key.lower()]=value.strip()
  n=int(headers['content-length']);body=b''
  while len(body)<n:
   chunk=p.stdout.read(n-len(body));assert chunk;body+=chunk
  result=json.loads(body);transcript.append(result);return result
 def answer(ident):
  while True:
   result=receive()
   if result.get('id')==ident:return result
 def diagnosed(uri):
  while True:
   result=receive()
   if result.get('method')=='textDocument/publishDiagnostics' and result['params']['uri']==uri:return result['params']
 def symbols(uri,ident):
  send('textDocument/documentSymbol',{'textDocument':{'uri':uri}},ident);return answer(ident)['result']
 try:
  send('initialize',{},1);assert answer(1)['result']['capabilities']['documentSymbolProvider'] is True
  send('initialized',{});checks.append('standard documentSymbol capability advertised')
  shared=OUT/'shared.gsx';shared.write_text('struct Hidden { count:i64 }\nfn Shared(){ return <p>Shared</p>; }\n')
  document=OUT/'main.gsx';uri=document.as_uri()
  body='import.shared;\nstruct Profile { count:i64, label:string }\nfn Badge(){ return <p>😀</p>; } fn Panel(value:i64){ return <p>{value}</p>; }\nfn /* π 🪿 declaration */ App() {\n    signal count=1;\n    let label="ready";\n    return <><Panel value={1}/><Shared/></>;\n}\n'
  send('textDocument/didOpen',{'textDocument':{'uri':uri,'languageId':'gsx','version':1,'text':body}});initial=diagnosed(uri);assert initial['diagnostics']==[],initial
  rows=symbols(uri,2);assert [r['name'] for r in rows]==['Badge','Panel','value','App','count','label','Profile','count','label'],rows
  assert [r['kind'] for r in rows]==[12,12,13,12,13,14,23,8,8],rows
  assert all(r['location']['uri']==uri for r in rows)
  assert all(r.get('containerName')=='Profile' for r in rows if r['kind']==8),rows
  profile_count=next(r for r in rows if r['name']=='count' and r.get('containerName')=='Profile')
  assert profile_count['location']['range']=={'start':{'line':1,'character':17},'end':{'line':1,'character':22}},profile_count
  prefix=body.splitlines()[2].split('Panel',1)[0];column=len(prefix.encode('utf-16-le'))//2
  panel=next(r for r in rows if r['name']=='Panel' and r.get('containerName') is None)
  assert panel['location']['range']=={'start':{'line':2,'character':column},'end':{'line':2,'character':column+5}},panel
  panel_value=next(r for r in rows if r['name']=='value' and r.get('containerName')=='Panel')
  assert panel_value['location']['range']=={'start':{'line':2,'character':41},'end':{'line':2,'character':46}},panel_value
  send('textDocument/hover',{'textDocument':{'uri':uri},'position':{'line':2,'character':43}},7)
  prop_hover=answer(7)
  assert prop_hover['result']['contents']['value']=='**parameter Panel.value: i64**',prop_hover
  app_count=next(r for r in rows if r['name']=='count' and r.get('containerName')=='App')
  assert app_count['location']['range']=={'start':{'line':4,'character':11},'end':{'line':4,'character':16}},app_count
  app_label=next(r for r in rows if r['name']=='label' and r.get('containerName')=='App')
  assert app_label['location']['range']=={'start':{'line':5,'character':8},'end':{'line':5,'character':13}},app_label
  checks.append('component functions have exact UTF-16 identifier ranges and exclude imported definitions')
  changed=body.replace('Panel','Card')
  send('textDocument/didChange',{'textDocument':{'uri':uri,'version':2},'contentChanges':[{'text':changed}]});assert diagnosed(uri)['diagnostics']==[]
  changed_rows=symbols(uri,3)
  assert [r['name'] for r in changed_rows]==['Badge','Card','value','App','count','label','Profile','count','label']
  assert any(r['name']=='value' and r.get('containerName')=='Card' and r['kind']==13 for r in changed_rows)
  checks.append('unsaved rename updates outline from the real compiler overlay')
  send('textDocument/didChange',{'textDocument':{'uri':uri,'version':3},'contentChanges':[{'text':'fn App( {\n'}]});assert diagnosed(uri)['diagnostics']
  assert symbols(uri,4)==[];checks.append('failed analysis returns an empty outline, never diagnostic objects')
  send('textDocument/didClose',{'textDocument':{'uri':uri}});assert diagnosed(uri)['diagnostics']==[]
  assert symbols(uri,5)==[];checks.append('closed document does not retain stale symbols')
  send('shutdown',{},6);assert answer(6)['result'] is None;send('exit');p.wait(timeout=5);assert p.returncode==0
 finally:
  if p.poll() is None:p.kill();p.wait()
assert not list(OUT.glob('*.wasm')) and not (OUT/'client.goose').exists()
(OUT/'report.json').write_text(json.dumps({'passed':True,'checks':checks,'tool':str(tool),'toolSha256':hashlib.sha256(tool.read_bytes()).hexdigest(),'noNativeWasmBuilds':True,'fullSuiteRun':False},indent=2)+'\n')
(OUT/'transcript.json').write_text(json.dumps(transcript,indent=2,ensure_ascii=False)+'\n')
print('PASS',len(checks),'compiler-owned LSP component-outline checks')
