#!/usr/bin/env python3
"""Relocated installed-profile runtime proof; no consumer Python/Node in PATH."""
from pathlib import Path
import hashlib,json,os,shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=Path(os.environ.get('GANDR_RUNTIME_TEST_OUTPUT',str(ROOT/'build/installed-runtime')));OUT.mkdir(parents=True,exist_ok=True)
BUNDLE=Path(os.environ.get('GANDR_RUNTIME_TEST_SDK',str(ROOT/'build/tool-dist')))
node=shutil.which('node');assert node
profile=os.environ.get('GANDR_RUNTIME_TEST_PROFILE','constants');assert profile in {'constants','helpers','keyboard','submit'},profile
namespace={'helpers':'text_helper_model','keyboard':'keyboard_async_model','submit':'submit_async_model'}.get(profile,'constant_model')
manifest=json.loads((BUNDLE/'manifest.json').read_text())
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
with tempfile.TemporaryDirectory(prefix='gandr-sdk-runtime-') as temporary:
 base=Path(temporary);sdk=base/'sdk';project=base/'project';project.mkdir();shutil.copytree(BUNDLE,sdk)
 for relative,item in manifest['files'].items():
  file=sdk/relative;assert file.is_file() and file.stat().st_size==item['bytes'] and sha(file)==item['sha256'],relative
 system=base/'system-bin';system.mkdir()
 for name in ['gcc','cc','as','ld','ar','pkg-config','bash','mkdir','cp','rm','mktemp','uname','dirname','cat','readlink']:
  real=shutil.which(name);assert real,name;(system/name).symlink_to(real)
 assert not (system/'python3').exists() and not (system/'node').exists()
 environment=os.environ|{'PATH':str(system),'GOOSE_HOME':str(base/'goose-home'),'GANDR_PROJECT_ROOT':str(sdk/'framework'),'GANDR_REPO_ROOT':str(sdk/'framework'),'GANDR_TEST_RESULTS_DIR':'build'}
 for name in ['Component.gsx','Functions.gsx','capabilities.goose']:
  folder={'helpers':'async_helpers','keyboard':'async_keyboard','submit':'async_submit'}.get(profile,'async_constants') if name!='capabilities.goose' else 'async_constants'
  shutil.copy2(ROOT/'examples'/folder/name,project/name)
 generated=project/'generated';native=project/'probe';wasm=project/'probe.wasm'
 log=(OUT/'build.log').open('w')
 def run(*args):subprocess.run(list(map(str,args)),cwd=project,env=environment,check=True,stdout=log,stderr=subprocess.STDOUT)
 try:
  run(sdk/'bin/gsxc',project/'Component.gsx','--async-view','--functions',project/'Functions.gsx','--support',project/'capabilities.goose','--namespace',namespace,'--support-namespace','constant_model_support','--out',generated)
  for source in generated.glob('*.goose'):
   for line in source.read_text().splitlines():
    if line.strip().startswith('import '):assert str(ROOT) not in line,line
  proof=generated/'probe.goose';proof.write_text('''import std;
import constant_model_owner;
import async_tasks from "'''+str(sdk/'framework/packages/runtime/tasks')+'''";
namespace o=constant_model_owner;namespace q=async_tasks;
fn gather(m:o::Owner&,work:q::Work[>..]&) {
 work.clear();loop {let w,ok=o::take_work(m);if !ok {break;}if w.kind==q::START {work.push(w);}}
}
fn main(){
 var m=o::begin();var work:q::Work[>..]=[];gather(m,work);
 assert(work.len==1&&work[0].request.key==7);
 assert(o::complete(m,work[0].ticket,200,"7"));
 assert(m.has_view&&m.published.v1==7);gather(m,work);
 o::published(m);o::stage(m,0);o::flush(m);gather(m,work);
 assert(work.len==0&&m.published.v0==1&&m.published.v1==7);
 print("PASS relocated async SDK ",m.published.v1," ",m.published.v0);o::dispose(m);
}
''')
  if profile in {'helpers','keyboard','submit'}:
   folder={'helpers':'async_helpers','keyboard':'async_keyboard','submit':'async_submit'}[profile]
   proof.write_text((ROOT/'examples'/folder/'conformance.goose').read_text().replace('../../packages/runtime/tasks',str(sdk/'framework/packages/runtime/tasks')))
  run(sdk/'toolchains/goose/goose','build','--debug','--stdlib',sdk/'toolchains/goose/stdlib','--cc',shutil.which('gcc'),'-o',native,proof)
  output=subprocess.check_output([str(native)],cwd=project,env=environment)
  if profile in {'helpers','keyboard','submit'}:assert output.count(b'PASS ')==3
  else:assert output==b'PASS relocated async SDK 7 1\n'
  (OUT/'native-output.txt').write_bytes(output)
  run(sdk/'toolchains/goosew/goosew',proof,'--stdlib',sdk/'toolchains/goosew/stdlib-web','-O2','--wasm-max-pages','256','-o',wasm)
  shutil.copy2(native,OUT/'probe');shutil.copy2(wasm,OUT/'probe.wasm');shutil.copy2(proof,OUT/'probe.goose')
  for name in ['task-bridge.js','stream-clock.js']:
   assert (sdk/'framework/packages/browser'/name).read_bytes()==(ROOT/'packages/browser'/name).read_bytes()
 finally:log.close()
subprocess.run([node,str(ROOT/'tests/installed_async_runtime.mjs'),str(OUT/'probe.wasm'),str(OUT/'native-output.txt'),profile],cwd=ROOT,check=True)
(OUT/'report.json').write_text(json.dumps({'passed':True,'profile':profile,'sdkVersion':manifest['components']['gandr']['version'],'sdkManifestSha256':sha(BUNDLE/'manifest.json'),'nativeSha256':sha(OUT/'probe'),'wasmSha256':sha(OUT/'probe.wasm'),'relocatedOutsideCheckout':True,'consumerPython':False,'consumerNode':False,'wasmExecuted':True,'normalAppAsyncScaffoldingImplemented':False,'fullSuiteRun':False},indent=2)+'\n');print('PASS installed async runtime closure outside source checkout:',profile)
