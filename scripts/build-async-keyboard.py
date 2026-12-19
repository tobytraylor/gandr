#!/usr/bin/env python3
"""Build and execute the typed keyboard async-signal example."""
from pathlib import Path
import base64,hashlib,json,os,subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/async-keyboard';OUT.mkdir(parents=True,exist_ok=True)
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';ENV=os.environ|{'GANDR_TEST_RESULTS_DIR':'build'}
inputs=['examples/async_keyboard/Component.gsx','examples/async_keyboard/Functions.gsx','examples/async_constants/capabilities.goose','examples/async_keyboard/conformance.goose','scripts/build-async-keyboard.py','tests/async_keyboard.mjs','tests/async_keyboard_browser.mjs','tests/application_feature_fixture.mjs']
def fingerprints():return {name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in inputs}
def identity(path):return {'path':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
before=fingerprints()
def run(*argv):subprocess.run(list(map(str,argv)),cwd=ROOT,env=ENV,check=True)
run(ROOT/'scripts/gsxc',ROOT/inputs[0],'--async-view','--functions',ROOT/inputs[1],'--support',ROOT/inputs[2],'--namespace','keyboard_async_model','--support-namespace','constant_model_support','--out',OUT)
before['compiler']=hashlib.sha256((ROOT/'build/gsxc').read_bytes()).hexdigest()
(OUT/'conformance.goose').write_bytes((ROOT/inputs[3]).read_bytes())
run(ROOT/'scripts/goose','build','--debug','-o',OUT/'conformance',OUT/'conformance.goose')
proof=subprocess.run([str(OUT/'conformance'),str(OUT/'state.bin'),str(OUT/'body.html')],cwd=ROOT,env=ENV,capture_output=True,check=True)
(OUT/'native-output.txt').write_bytes(proof.stdout);(OUT/'native-stderr.txt').write_bytes(proof.stderr)
assert proof.stdout.count(b'PASS ')==3
public=ROOT/'build/public/async-keyboard.wasm';public.parent.mkdir(parents=True,exist_ok=True)
for source,target in [('conformance.goose',OUT/'conformance.wasm'),('client.goose',public)]:run(TOOL/'bin/goosew',OUT/source,'--stdlib',TOOL/'stdlib-web','-O2','--wasm-max-pages','256','-o',target)
run('node',ROOT/'tests/async_keyboard.mjs')
assert fingerprints()=={k:v for k,v in before.items() if k!='compiler'}
assert hashlib.sha256((ROOT/'build/gsxc').read_bytes()).hexdigest()==before['compiler']
raw=(json.dumps({'files':before},sort_keys=True)+'\n').encode();(OUT/'source-inputs.json').write_bytes(raw)
fixture={'format':1,'id':'async-keyboard','planSha256':hashlib.sha256(raw).hexdigest(),'source':identity(ROOT/inputs[0]),'nativeProof':{'command':[str(OUT/'conformance')],'exitCode':proof.returncode,'log':identity(OUT/'native-output.txt')},'nativeBinary':identity(OUT/'conformance'),'initial':{'state':identity(OUT/'state.bin'),'html':identity(OUT/'body.html')},'wasm':identity(public)}
html=('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Async keyboard input</title></head><body><div id="solid-view">' +(OUT/'body.html').read_text()+'</div><script id="solid-state" type="application/octet-stream" data-wasm="/async-keyboard.wasm">' +base64.b64encode((OUT/'state.bin').read_bytes()).decode()+'</script><script type="module" src="/solid-bridge.js"></script></body></html>')
(ROOT/'build/public/async-keyboard.html').write_text(html)
(OUT/'browser-fixture.json').write_text(json.dumps(fixture,indent=2)+'\n')
(OUT/'report.json').write_text(json.dumps({'passed':True,'nativeChecks':3,'wasmChecks':3,'sourceInputs':before,'fullSuiteRun':False},indent=2)+'\n')
print('PASS typed keyboard async events: native/Wasm parity, owned completion and resumption')
