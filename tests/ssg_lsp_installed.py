#!/usr/bin/env python3
"""Relocated mixed rendering and native LSP without consumer Python or Node."""
from pathlib import Path
import json,subprocess,tempfile,shutil,os,hashlib,select
ROOT=Path(__file__).resolve().parents[1];OUT=Path(os.environ.get('GANDR_SSG_LSP_TEST_OUT',str(ROOT/'build/ssg-lsp/installed')));OUT.mkdir(parents=True,exist_ok=True)
SOURCE_BUNDLE=Path(os.environ.get('GANDR_SSG_LSP_TEST_SDK',str(ROOT/'build/tool-dist'))).resolve()
work=Path(tempfile.mkdtemp(prefix='gandr ssg lsp installed '));bundle=work/'tool bundle';shutil.copytree(SOURCE_BUNDLE,bundle)
manifest=json.loads((bundle/'manifest.json').read_text());assert all(hashlib.sha256((bundle/p).read_bytes()).hexdigest()==h['sha256'] for p,h in manifest['files'].items())
binpath=work/'prerequisites';binpath.mkdir()
for name in ['bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mkdir','mktemp','rm']:
 target=shutil.which(name);assert target,name;(binpath/name).symlink_to(target)
env={**os.environ,'PATH':str(binpath)};assert not shutil.which('python3',path=env['PATH']) and not shutil.which('node',path=env['PATH'])
def run(label,*args):
 r=subprocess.run([str(bundle/'gandr'),*map(str,args)],cwd=work,env=env,capture_output=True);(OUT/(label+'.log')).write_bytes(r.stdout+r.stderr);assert r.returncode==0,(label,r.stdout,r.stderr);return r
project=work/'mixed project';run('new','new',project,'--template','filesystem-site');(project/'build.goose').write_bytes((ROOT/'examples/routing/prerender/build.goose').read_bytes());run('check','check',project);run('build','build',project);run('warm','build',project);assert json.loads((project/'build/gandr/build-report.json').read_text())['nativeHost']=='reused';run('export','export',project)
hosting=json.loads((project/'build/gandr/static/hosting.json').read_text());assert {r['path'] for r in hosting['routes'] if r['mode']=='static'}=={'/about','/counter'};assert hosting['serverFallback'] is True
# Keep the input pipe open while analysis runs, as a real editor does. Sending
# shutdown/EOF with didOpen can cancel the pending worker before its diagnostic.
uri=(project/'routes/unsaved.gsx').as_uri();body=(ROOT/'examples/tooling/lsp/Invalid.gsx').read_text()
process=subprocess.Popen([str(bundle/'gandr'),'lsp'],cwd=project,env=env,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,bufsize=0)
responses=[];wire=bytearray()
def send(message):
 data=json.dumps(message,ensure_ascii=False).encode();process.stdin.write(f'Content-Length: {len(data)}\r\n\r\n'.encode()+data);process.stdin.flush()
def receive():
 assert select.select([process.stdout],[],[],10)[0], 'installed LSP response timeout'
 headers={}
 while True:
  line=process.stdout.readline();assert line,'installed LSP exited before response';wire.extend(line)
  if line in (b'\r\n',b'\n'):break
  name,value=line.decode().split(':',1);headers[name.lower()]=value.strip()
 size=int(headers['content-length']);data=bytearray()
 while len(data)<size:
  chunk=process.stdout.read(size-len(data));assert chunk,'truncated installed LSP response';data.extend(chunk)
 wire.extend(data);message=json.loads(data);responses.append(message);return message
try:
 send({'jsonrpc':'2.0','id':1,'method':'initialize','params':{'capabilities':{}}})
 initialized=receive();assert initialized['id']==1 and initialized['result']['capabilities']['positionEncoding']=='utf-16',initialized
 send({'jsonrpc':'2.0','method':'textDocument/didOpen','params':{'textDocument':{'uri':uri,'version':1,'text':body}}})
 while True:
  diagnostic=receive()
  if diagnostic.get('method')=='textDocument/publishDiagnostics' and diagnostic['params']['uri']==uri:break
 entry=diagnostic['params']['diagnostics'][0]
 assert entry.get('code')=='GSX001',diagnostic
 assert entry['data']['help']=={'path':'docs/diagnostics/GSX001.md'},entry
 send({'jsonrpc':'2.0','id':2,'method':'shutdown'});shutdown=receive();assert shutdown['id']==2 and shutdown['result'] is None,shutdown
 send({'jsonrpc':'2.0','method':'exit'});process.stdin.close();assert process.wait(timeout=5)==0
finally:
 if process.poll() is None:process.kill();process.wait()
 (OUT/'lsp.stderr').write_bytes(process.stderr.read());(OUT/'lsp.stdout').write_bytes(wire);(OUT/'lsp-responses.json').write_text(json.dumps(responses,indent=2)+'\n')
report={'work':str(work),'bundleFiles':len(manifest['files']),'sdkVersion':manifest['components']['gandr']['version'],'sdkManifestSha256':hashlib.sha256((SOURCE_BUNDLE/'manifest.json').read_bytes()).hexdigest(),'noConsumerPythonNode':True,'mixedRendering':True,'nativeWarmReuse':True,'installedPublicLsp':True,'lspResponses':responses,'fullSuiteRun':False};(OUT/'report.json').write_text(json.dumps(report,indent=2)+'\n');print('Installed mixed build/export and public native LSP passed without consumer Python/Node')
