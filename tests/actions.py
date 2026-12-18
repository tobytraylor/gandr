#!/usr/bin/env python3
"""Execute the focused native action proof and build its Wasm counterpart."""
from pathlib import Path
import importlib.util,json,subprocess,sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
spec=importlib.util.spec_from_file_location('actions_builder',ROOT/'scripts/build-actions.py')
builder=importlib.util.module_from_spec(spec);spec.loader.exec_module(builder)
manifest=builder.build();assert manifest['format']==18 and manifest['profile']=='actions-v1'
out=ROOT/'build/actions'
fields={f['name']:f['field'] for f in manifest['fields']}
action=manifest['actions'][0]
def event_for(name):
 field=fields[name]
 return next(e['id'] for e in manifest['events'] if any(i.get('field')==field for i in e['instructions']))
source=(ROOT/'tests/fixtures/actions/conformance.goose').read_text()
values={'TASK_RUNTIME':str(ROOT/'packages/runtime/tasks'),'RESULT':fields['response'],'NAME':fields['name'],'PLAN':fields['plan'],'CONTACT':fields['contact'],'PENDING':'v'+str(action['pending']),'NAME_EVENT':event_for('name'),'PLAN_EVENT':event_for('plan'),'CONTACT_EVENT':event_for('contact'),'ACTION_EVENT':action['event']}
for key,value in values.items():source=source.replace('__'+key+'__',str(value))
fixture=out/'conformance.goose';fixture.write_text(source)
subprocess.run(['scripts/goose','build','--debug','-o',str(out/'conformance'),str(fixture)],cwd=ROOT,check=True)
r=subprocess.run([str(out/'conformance'),str(out/'ready.bin')],cwd=ROOT,capture_output=True,text=True)
(out/'native-output.txt').write_text(r.stdout)
(out/'native-stderr.txt').write_text(r.stderr)
print(r.stdout,end='');assert r.returncode==0,r.stderr
cases=r.stdout.strip().splitlines();assert len(cases)==6 and all(s.startswith('PASS ')for s in cases)
subprocess.run([str(builder.TOOL/'bin/goosew'),str(fixture),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
(out/'native-checks.json').write_text(json.dumps({'cases':len(cases),'nativeExecuted':True,'wasmBuilt':True,'fullSuiteRun':False,'testArtifactNote':'Conformance Wasm deliberately includes native backend fixtures; only server-actions.wasm is the browser delivery artifact.'},indent=2)+'\n')
