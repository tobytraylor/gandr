#!/usr/bin/env python3
"""Build and execute the canonical async component focus/blur example."""
from pathlib import Path
import base64,hashlib,json,os,subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/async-focus';OUT.mkdir(parents=True,exist_ok=True)
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';ENV=os.environ|{'GANDR_TEST_RESULTS_DIR':'build'}
inputs=['examples/async_focus/Component.gsx','examples/async_constants/Functions.gsx','examples/async_constants/capabilities.goose','examples/async_focus/conformance.goose','scripts/build-async-focus.py','tests/async_focus.mjs','tests/async_focus_browser.mjs','tests/application_feature_fixture.mjs','tests/fixtures/async-focus/Dependencies.gsx','tests/fixtures/async-focus/dependencies.goose']
def fingerprints():return {name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in inputs}
def identity(path):return {'path':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
before=fingerprints()
def run(*argv):subprocess.run(list(map(str,argv)),cwd=ROOT,env=ENV,check=True)
run(ROOT/'scripts/gsxc',ROOT/inputs[0],'--async-view','--functions',ROOT/inputs[1],'--support',ROOT/inputs[2],'--namespace','focus_model','--support-namespace','constant_model_support','--out',OUT)
before['compiler']=hashlib.sha256((ROOT/'build/gsxc').read_bytes()).hexdigest()
(OUT/'conformance.goose').write_bytes((ROOT/inputs[3]).read_bytes())
run(ROOT/'scripts/goose','build','--debug','-o',OUT/'conformance',OUT/'conformance.goose')
proof=subprocess.run([str(OUT/'conformance'),str(OUT/'state.bin'),str(OUT/'body.html')],cwd=ROOT,env=ENV,capture_output=True,check=True)
(OUT/'native-output.txt').write_bytes(proof.stdout);(OUT/'native-stderr.txt').write_bytes(proof.stderr)
assert proof.stdout.count(b'PASS ')==4
public=ROOT/'build/public/async-focus.wasm';public.parent.mkdir(parents=True,exist_ok=True)
for source,target in [('conformance.goose',OUT/'conformance.wasm'),('client.goose',public)]:run(TOOL/'bin/goosew',OUT/source,'--stdlib',TOOL/'stdlib-web','-O2','--wasm-max-pages','256','-o',target)
dependency=OUT/'dependencies';dependency.mkdir(exist_ok=True)
run(ROOT/'scripts/gsxc',ROOT/'tests/fixtures/async-focus/Dependencies.gsx','--async-view','--functions',ROOT/inputs[1],'--support',ROOT/inputs[2],'--namespace','dependency_focus_model','--support-namespace','constant_model_support','--out',dependency)
(dependency/'conformance.goose').write_bytes((ROOT/'tests/fixtures/async-focus/dependencies.goose').read_bytes())
run(ROOT/'scripts/goose','build','--debug','-o',dependency/'conformance',dependency/'conformance.goose')
dependency_proof=subprocess.run([str(dependency/'conformance')],cwd=ROOT,env=ENV,capture_output=True,check=True)
(dependency/'native-output.txt').write_bytes(dependency_proof.stdout);assert dependency_proof.stdout.count(b'PASS ')==2
run(TOOL/'bin/goosew',dependency/'conformance.goose','--stdlib',TOOL/'stdlib-web','-O2','--wasm-max-pages','256','-o',dependency/'conformance.wasm')
run('node',ROOT/'tests/async_focus.mjs')
assert fingerprints()=={k:v for k,v in before.items() if k!='compiler'}
assert hashlib.sha256((ROOT/'build/gsxc').read_bytes()).hexdigest()==before['compiler']
raw=(json.dumps({'files':before},sort_keys=True)+'\n').encode();(OUT/'source-inputs.json').write_bytes(raw)
fixture={'format':1,'id':'async-focus','planSha256':hashlib.sha256(raw).hexdigest(),'source':identity(ROOT/inputs[0]),'nativeProof':{'command':[str(OUT/'conformance')],'exitCode':proof.returncode,'log':identity(OUT/'native-output.txt')},'nativeBinary':identity(OUT/'conformance'),'initial':{'state':identity(OUT/'state.bin'),'html':identity(OUT/'body.html')},'wasm':identity(public)}
html=('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Async focus</title></head><body><div id="solid-view">' +(OUT/'body.html').read_text()+'</div><script id="solid-state" type="application/octet-stream" data-wasm="/async-focus.wasm">' +base64.b64encode((OUT/'state.bin').read_bytes()).decode()+'</script><script type="module" src="/solid-bridge.js"></script></body></html>')
(ROOT/'build/public/async-focus.html').write_text(html)
(OUT/'browser-fixture.json').write_text(json.dumps(fixture,indent=2)+'\n')
(OUT/'report.json').write_text(json.dumps({'passed':True,'nativeChecks':6,'wasmChecks':6,'sourceInputs':before,'fullSuiteRun':False},indent=2)+'\n')
print('PASS async focus/blur: native/Wasm parity and pending-work retention')
