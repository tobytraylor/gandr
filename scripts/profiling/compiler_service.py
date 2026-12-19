#!/usr/bin/env python3
"""Diagnostic GSX-only batch comparison; no quiet-machine or application timing claim."""
from pathlib import Path
import hashlib,json,os,socket,struct,subprocess,time
ROOT=Path(__file__).resolve().parents[2];OUT=ROOT/'build/b328/timing';OUT.mkdir(parents=True,exist_ok=True)
compiler=ROOT/'build/gsxc';source=OUT/'Page.gsx';source.write_text('fn Page(){ return <p>Representative route</p>; }\n')
shared=ROOT/'website/components.gsx';env=os.environ|{'GANDR_REPO_ROOT':str(ROOT),'GANDR_PROJECT_ROOT':str(ROOT)}
log=(OUT/'compile.log').open('wb');a,b=socket.socketpair();a.settimeout(30)
start=time.perf_counter();process=subprocess.Popen([str(compiler),'--serve-fd',str(b.fileno())],pass_fds=[b.fileno()],cwd=ROOT,env=env,stdout=log,stderr=log);b.close()
def exact(n):
 data=b''
 while len(data)<n:
  part=a.recv(n-len(data));assert part;data+=part
 return data
def request(args):
 raw=json.dumps(args).encode();a.sendall(struct.pack('=I',len(raw))+raw);r=json.loads(exact(struct.unpack('=I',exact(4))[0]));assert r['status']==0,r;return r
def args(i):return [str(compiler),str(source),'--include',str(shared),'--root','Page','--namespace',f'page_{i}','--out',str(OUT/f'page_{i}')]
def artifacts(i):return {str(p.relative_to(OUT/f'page_{i}')):hashlib.sha256(p.read_bytes()).hexdigest() for p in (OUT/f'page_{i}').rglob('*') if p.is_file()}
try:
 cold=request(args(0));cold_s=time.perf_counter()-start
 start=time.perf_counter();responses=[request(args(i)) for i in range(1,25)];warm_s=time.perf_counter()-start
 resident={i:artifacts(i) for i in range(25)}
 start=time.perf_counter()
 for i in range(1,25):subprocess.run(args(i),cwd=ROOT,env=env,stdout=log,stderr=log,check=True)
 standalone_s=time.perf_counter()-start
 assert all(artifacts(i)==resident[i] for i in range(1,25))
 source.write_text('fn Page(){ return <p>Changed representative route</p>; }\n')
 start=time.perf_counter();changed=request(args(0));changed_s=time.perf_counter()-start
 assert changed['prefixReused'] and responses[-1]['prefixParses']==1
finally:a.close();process.wait(timeout=5);log.close()
report={'scope':'diagnostic GSX-only, 24 changed targets with real website shared components','quietMachine':False,'compilerSha256':hashlib.sha256(compiler.read_bytes()).hexdigest(),'sharedSha256':hashlib.sha256(shared.read_bytes()).hexdigest(),'coldServiceAndFirstPageSeconds':cold_s,'warm24PageBatchSeconds':warm_s,'standalone24PageBatchSeconds':standalone_s,'onePageEditSeconds':changed_s,'sharedPrefixParses':responses[-1]['prefixParses'],'standaloneByteParity':True,'nativeWasmBuildsIncluded':False}
(OUT/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
