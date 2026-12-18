#!/usr/bin/env python3
"""Relocated mixed rendering and native LSP without consumer Python or Node."""
from pathlib import Path
import json,subprocess,tempfile,shutil,os,hashlib
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/ssg-lsp/installed';OUT.mkdir(parents=True,exist_ok=True)
work=Path(tempfile.mkdtemp(prefix='gandr ssg lsp installed '));bundle=work/'tool bundle';shutil.copytree(ROOT/'build/tool-dist',bundle)
manifest=json.loads((bundle/'manifest.json').read_text());assert all(hashlib.sha256((bundle/p).read_bytes()).hexdigest()==h['sha256'] for p,h in manifest['files'].items())
binpath=work/'prerequisites';binpath.mkdir()
for name in ['bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mkdir','mktemp','rm']:
 target=shutil.which(name);assert target,name;(binpath/name).symlink_to(target)
env={**os.environ,'PATH':str(binpath)};assert not shutil.which('python3',path=env['PATH']) and not shutil.which('node',path=env['PATH'])
def run(label,*args):
 r=subprocess.run([str(bundle/'gandr'),*map(str,args)],cwd=work,env=env,capture_output=True);(OUT/(label+'.log')).write_bytes(r.stdout+r.stderr);assert r.returncode==0,(label,r.stdout,r.stderr);return r
project=work/'mixed project';run('new','new',project,'--template','filesystem-site');(project/'build.goose').write_bytes((ROOT/'examples/routing/prerender/build.goose').read_bytes());run('check','check',project);run('build','build',project);run('warm','build',project);assert json.loads((project/'build/gandr/build-report.json').read_text())['nativeHost']=='reused';run('export','export',project)
hosting=json.loads((project/'build/gandr/static/hosting.json').read_text());assert {r['path'] for r in hosting['routes'] if r['mode']=='static'}=={'/about','/counter'};assert hosting['serverFallback'] is True
# Deliver a complete LSP conversation to the installed public command.
uri=(project/'routes/unsaved.gsx').as_uri();body=(ROOT/'examples/tooling/lsp/Invalid.gsx').read_text()
messages=[{'jsonrpc':'2.0','id':1,'method':'initialize','params':{'capabilities':{}}},{'jsonrpc':'2.0','method':'textDocument/didOpen','params':{'textDocument':{'uri':uri,'version':1,'text':body}}},{'jsonrpc':'2.0','id':2,'method':'shutdown'},{'jsonrpc':'2.0','method':'exit'}]
wire=b''
for m in messages:
 data=json.dumps(m,ensure_ascii=False).encode();wire+=f'Content-Length: {len(data)}\r\n\r\n'.encode()+data
r=subprocess.run([str(bundle/'gandr'),'lsp'],cwd=project,env=env,input=wire,capture_output=True,timeout=10);(OUT/'lsp.stderr').write_bytes(r.stderr);assert r.returncode==0,(r.returncode,r.stderr);remaining=r.stdout;responses=[]
while remaining:
 header,remaining=remaining.split(b'\r\n\r\n',1);length=int(header.split(b':',1)[1]);responses.append(json.loads(remaining[:length]));remaining=remaining[length:]
assert responses[0]['result']['capabilities']['positionEncoding']=='utf-16';diagnostic=next(m for m in responses if m.get('method')=='textDocument/publishDiagnostics');assert diagnostic['params']['diagnostics'][0]['code']=='GSX001';assert responses[-1]['result'] is None
report={'work':str(work),'bundleFiles':len(manifest['files']),'noConsumerPythonNode':True,'mixedRendering':True,'nativeWarmReuse':True,'installedPublicLsp':True,'lspResponses':responses,'fullSuiteRun':False};(OUT/'report.json').write_text(json.dumps(report,indent=2)+'\n');print('Installed mixed build/export and public native LSP passed without consumer Python/Node')
