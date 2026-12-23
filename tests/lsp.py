#!/usr/bin/env python3
"""Actual framed compiler LSP conversations, unsaved imports and UTF-16 positions."""
from pathlib import Path
import subprocess,json,os,select,time,hashlib
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/ssg-lsp/lsp';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'--help'],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
checks=[]
def opening_position(source):
 prefix=source[:source.index('<')+1]
 return {'line':prefix.count('\n'),'character':len(prefix.rsplit('\n',1)[-1].encode('utf-16-le'))//2}
with (OUT/'stderr.log').open('wb') as log:
 p=subprocess.Popen([str(ROOT/'build/gsxc'),'--lsp'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=log,bufsize=0,cwd=OUT)
 def send(message):
  data=json.dumps(message,ensure_ascii=False).encode();p.stdin.write(f'Content-Length: {len(data)}\r\n\r\n'.encode()+data);p.stdin.flush()
 def receive():
  ready=select.select([p.stdout],[],[],8)[0];assert ready,'LSP response timeout'
  headers={}
  while True:
   line=p.stdout.readline();assert line,'LSP exited unexpectedly'
   if line in (b'\r\n',b'\n'):break
   key,value=line.decode().split(':',1);headers[key.lower()]=value.strip()
  left=int(headers['content-length']);body=b''
  while len(body)<left:body+=p.stdout.read(left-len(body))
  result=json.loads(body);(OUT/'transcript.jsonl').open('a').write(json.dumps(result,ensure_ascii=False)+'\n');return result
 def notification(method,params):send({'jsonrpc':'2.0','method':method,'params':params})
 def diagnostic(uri):
  while True:
   r=receive()
   if r.get('method')=='textDocument/publishDiagnostics' and r['params']['uri']==uri:return r['params']
 try:
  send({'jsonrpc':'2.0','id':0,'method':'textDocument/hover','params':{}});assert receive()['error']['code']==-32002
  send({'jsonrpc':'2.0','id':'init','method':'initialize','params':{'capabilities':{},'rootUri':OUT.as_uri()}})
  r=receive();assert r['id']=='init' and r['result']['capabilities']['positionEncoding']=='utf-16' and r['result']['capabilities']['textDocumentSync']['change']==2 and r['result']['capabilities']['completionProvider'] and r['result']['capabilities']['hoverProvider'] and r['result']['capabilities']['definitionProvider'];checks.append('stdio initialization, incremental UTF-16 sync and bounded completion/hover/definition capability advertisement')
  file=OUT/'unsaved 🦢.gsx';uri=file.as_uri();body=(ROOT/'examples/tooling/lsp/Correct.gsx').read_text()
  notification('textDocument/didOpen',{'textDocument':{'uri':uri,'languageId':'gsx','version':1,'text':body}});r=diagnostic(uri);assert r['version']==1 and r['diagnostics']==[] and not file.exists();checks.append('new unsaved file uses real parser and lowerer without writing it')
  broken=(ROOT/'examples/tooling/lsp/Invalid.gsx').read_text()
  notification('textDocument/didChange',{'textDocument':{'uri':uri,'version':2},'contentChanges':[{'text':broken}]});r=diagnostic(uri);d=r['diagnostics'][0];assert d['code']=='GSX001' and 'unknown component' in d['message'];prefix=broken[:broken.index('Missing')];expected=len(prefix.rsplit('\n',1)[-1].encode('utf-16-le'))//2;assert d['range']['start']=={'line':prefix.count('\n'),'character':expected},(d,expected);checks.append('shared component diagnostic and non-BMP UTF-16 position')
  notification('textDocument/didChange',{'textDocument':{'uri':uri,'version':3},'contentChanges':[{'text':body}]});assert diagnostic(uri)['diagnostics']==[];checks.append('fail-fast analysis does not kill server; later edit clears diagnostics')
  # A stale edit must not replace version3. Request a reply after it to establish ordering.
  notification('textDocument/didChange',{'textDocument':{'uri':uri,'version':2},'contentChanges':[{'text':broken}]});send({'jsonrpc':'2.0','id':9,'method':'textDocument/completion','params':{'textDocument':{'uri':uri},'position':opening_position(body)}});completion=receive();assert completion['id']==9 and any(item['label']=='App' for item in completion['result']['items']);checks.append('semantic completion uses declared components after a stale edit is ignored')
  notification('textDocument/didChange',{'textDocument':{'uri':uri,'version':3},'contentChanges':[{'text':body}]});send({'jsonrpc':'2.0','id':10,'method':'textDocument/hover','params':{'textDocument':{'uri':uri},'position':{'line':0,'character':4}}});hover=receive();assert hover['id']==10 and 'App' in hover['result']['contents']['value'];checks.append('semantic hover reports compiler-recorded component props')
  send({'jsonrpc':'2.0','id':17,'method':'textDocument/definition','params':{'textDocument':{'uri':uri},'position':{'line':0,'character':4}}});definition=receive();assert definition['id']==17 and definition['result'][0]['uri']==uri and definition['result'][0]['range']['start']=={'line':0,'character':3};checks.append('local component definition returns exact declaration range')
  prop_file=OUT/'props.gsx';prop_uri=prop_file.as_uri();prop_body='fn Card(title: string) { return <p>{title}</p>; }\n';notification('textDocument/didOpen',{'textDocument':{'uri':prop_uri,'languageId':'gsx','version':1,'text':prop_body}});assert diagnostic(prop_uri)['diagnostics']==[];send({'jsonrpc':'2.0','id':11,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':0,'character':5}}});prop_hover=receive();assert 'title: string' in prop_hover['result']['contents']['value'];checks.append('hover exposes declared compiler prop type')
  exact_body='fn Card(title: string) { return <p>{title}</p>; }\nfn Other() { return <><Card title={"x"} /><Card title={"y"} /></>; } // <Card>\nfn Holder() { let text = "<Card>"; return <p>{text}</p>; }\nfn Emoji() { return <p>é 🦢 <Card title={"x"} /></p>; }\n';doc_version=2;notification('textDocument/didChange',{'textDocument':{'uri':prop_uri,'version':doc_version},'contentChanges':[{'text':exact_body}]});assert diagnostic(prop_uri)['diagnostics']==[];tag_line=exact_body.splitlines()[1];send({'jsonrpc':'2.0','id':12,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':1,'character':tag_line.index('Card')}}});assert 'Card' in receive()['result']['contents']['value'];second=tag_line.index('Card',tag_line.index('Card')+1);send({'jsonrpc':'2.0','id':13,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':1,'character':second}}});assert 'Card' in receive()['result']['contents']['value'];checks.append('hover selects exact component token among two same-line tags')
  send({'jsonrpc':'2.0','id':14,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':1,'character':tag_line.rindex('Card')}}});assert receive()['result'] is None;holder_line=exact_body.splitlines()[2];send({'jsonrpc':'2.0','id':15,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':2,'character':holder_line.index('Card')}}});assert receive()['result'] is None;emoji_line=exact_body.splitlines()[3];emoji_character=len(emoji_line[:emoji_line.index('Card')].encode('utf-16-le'))//2;send({'jsonrpc':'2.0','id':16,'method':'textDocument/hover','params':{'textDocument':{'uri':prop_uri},'position':{'line':3,'character':emoji_character}}});assert 'Card' in receive()['result']['contents']['value'];checks.append('hover rejects comments/strings and maps UTF-16 after accented/non-BMP text')
  notification('textDocument/didClose',{'textDocument':{'uri':uri}});assert diagnostic(uri)['diagnostics']==[]
  shared=OUT/'card.gsx';shared.write_text('fn Card() { return <p>Disk version</p>; }\n');main=OUT/'app.gsx';main.write_text('import.card;\nfn App() { return <Card />; }\n');main_uri=main.as_uri();shared_uri=shared.as_uri()
  notification('textDocument/didOpen',{'textDocument':{'uri':main_uri,'languageId':'gsx','version':1,'text':main.read_text()}});assert diagnostic(main_uri)['diagnostics']==[]
  notification('textDocument/didOpen',{'textDocument':{'uri':shared_uri,'languageId':'gsx','version':1,'text':'fn Card() { return <Missing />; }\n'}});r=diagnostic(main_uri);assert r['diagnostics'] and 'card.gsx' in r['diagnostics'][0]['message'];assert diagnostic(shared_uri)['diagnostics'];notification('textDocument/didChange',{'textDocument':{'uri':shared_uri,'version':2},'contentChanges':[{'text':'fn Card() { return <p>Overlay</p>; }\n'}]});assert diagnostic(main_uri)['diagnostics']==[];send({'jsonrpc':'2.0','id':18,'method':'textDocument/definition','params':{'textDocument':{'uri':main_uri},'position':{'line':1,'character':22}}});
  while True:
   imported_definition=receive()
   if imported_definition.get('id')==18: break
  assert imported_definition['result'][0]['uri']==shared_uri and imported_definition['result'][0]['range']['start']=={'line':0,'character':3};checks.append('imported unsaved component definition resolves overlay source and range')
  notification('textDocument/didClose',{'textDocument':{'uri':shared_uri}});assert diagnostic(shared_uri)['diagnostics']==[];assert diagnostic(main_uri)['diagnostics']==[];checks.append('closing overlay restores disk import and clears diagnostics')
  send({'jsonrpc':'2.0','id':99,'method':'shutdown'});
  while True:
   shutdown=receive()
   if shutdown.get('id')==99: break
  assert shutdown['result'] is None;notification('exit',{});assert p.wait(timeout=5)==0;checks.append('clean shutdown and exit')
  # Explicit relative includes use the same canonical coordinates as unsaved URIs.
  p=subprocess.Popen([str(ROOT/'build/gsxc'),'--lsp','--include','shared.gsx'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=log,bufsize=0,cwd=OUT)
  (OUT/'shared.gsx').write_text('fn Shared() { return <p>Disk</p>; }\n')
  send({'jsonrpc':'2.0','id':20,'method':'initialize','params':{'capabilities':{}}});assert receive()['result']
  consumer=(OUT/'consumer.gsx').as_uri();shared=(OUT/'shared.gsx').as_uri()
  notification('textDocument/didOpen',{'textDocument':{'uri':consumer,'version':1,'text':'fn App() { return <Shared />; }'}});assert diagnostic(consumer)['diagnostics']==[]
  notification('textDocument/didOpen',{'textDocument':{'uri':shared,'version':1,'text':'fn Shared() { return <Missing />; }'}});assert diagnostic(consumer)['diagnostics'];assert diagnostic(shared)['diagnostics'];checks.append('relative include context shares canonical unsaved buffer identities')
  send({'jsonrpc':'2.0','id':21,'method':'shutdown'});assert receive()['result'] is None;notification('exit',{});assert p.wait(timeout=5)==0
 finally:
  if p.poll() is None:p.kill();p.wait()
# Editor checks must not emit model/client/native/Wasm artifacts.
assert not list(OUT.glob('*.wasm')) and not list(OUT.glob('*_model.goose')) and not (OUT/'client.goose').exists()
(OUT/'report.json').write_text(json.dumps({'checks':checks,'compilerSha256':hashlib.sha256((ROOT/'build/gsxc').read_bytes()).hexdigest(),'noNativeWasmBuilds':True,'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'compiler LSP checks passed')
