#!/usr/bin/env python3
"""Native per-route GSX cache proof, with actual compiler and page-Wasm outputs."""
import json, os, shutil, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/native-watch/gsx-cache'
if OUT.exists(): shutil.rmtree(OUT)
(OUT/'routes').mkdir(parents=True);(OUT/'helpers').mkdir()
(OUT/'components.gsx').write_text('fn Shared(){return <p>shared</p>;}\n')
(OUT/'helpers/scales.goose').write_text('namespace scales; import std; fn identity(value:i64)->i64 {value}\n')
(OUT/'routes/one.gsx').write_text('import scales from "../helpers"; fn Page(){signal count=0;signal doubled=scales::identity(count * 2);return <main><p>{doubled}</p><button onClick={()=>count++}>One</button></main>;}\n')
(OUT/'routes/two.gsx').write_text('fn Page(){signal count=0;return <main><p>{count}</p><button onClick={()=>count++}>Two</button></main>;}\n')
TOOL=ROOT/'.tools/goose-v2026.6-linux-x64';WASM=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
env=os.environ|{'GANDR_GSXC':str(ROOT/'build/gsxc'),'GANDR_GSROUTES':str(ROOT/'build/gsroutes'),'GANDR_GOOSE':str(TOOL/'goose'),'GANDR_NATIVE_STDLIB':str(TOOL/'stdlib'),'GANDR_WASM':str(WASM/'bin/goosew'),'GANDR_WASM_STDLIB':str(WASM/'stdlib-web'),'GANDR_TEST_RESULTS_DIR':'build'}
def run(label):
 r=subprocess.run([str(ROOT/'build/site-build'),str(OUT),'routes','components.gsx','build/site','build/site/public/pages'],cwd=ROOT,env=env,text=True,capture_output=True)
 (OUT/f'build/{label}.log').write_text(r.stdout+r.stderr)
 assert r.returncode==0,r.stdout+r.stderr
 return r.stdout
first=run('cold');assert first.count('gsx built ')==2
plan=json.loads((OUT/'build/site/plan.json').read_text());module={r['path']:r['module'] for r in plan['routes']}
def snapshots():
 return {str(p): (p.stat().st_mtime_ns,p.read_bytes()) for m in module.values() for p in [OUT/f'build/site/{m}/{m}.goose',OUT/f'build/site/{m}/client.goose',OUT/f'build/site/{m}/manifest.json',OUT/f'build/site/public/pages/{m}.wasm']}
before=snapshots();warm=run('warm');assert warm.count('gsx reused ')==2;assert snapshots()==before
p=OUT/'routes/one.gsx';p.write_text(p.read_text().replace('>One<','>Changed<'))
changed=run('one-route');assert changed.count('gsx built ')==1 and changed.count('gsx reused ')==1
for name,identity in before.items():
 if module['/two'] in name: assert snapshots()[name]==identity
helper=OUT/'helpers/scales.goose';helper.write_text(helper.read_text().replace('{value}','{value + 1}'))
changed=run('helper');assert changed.count('gsx built ')==1 and changed.count('gsx reused ')==1
(OUT/'components.gsx').write_text('fn Shared(){return <p>shared changed</p>;}\n')
changed=run('shared');assert changed.count('gsx built ')==2
m=module['/two'];p=OUT/f'build/site/{m}/{m}.goose';p.write_text(p.read_text()+'\n// changed output\n')
changed=run('output-repair');assert changed.count('gsx built ')==1 and changed.count('gsx reused ')==1
(OUT/'build/report.json').write_text(json.dumps({'checks':['cold compile','warm preserves bytes/mtimes','one route rebuild','transitive Goose helper invalidation','shared invalidation','generated output repair'],'fullSuiteRun':False},indent=2)+'\n')
print('PASS 6 per-route native GSX cache checks')
