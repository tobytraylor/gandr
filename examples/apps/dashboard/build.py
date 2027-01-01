#!/usr/bin/env python3
"""Build the complete dashboard sample using the shared Gandr toolchain."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import sys,subprocess,json,hashlib
ROOT=Path(__file__).resolve().parents[3];HERE=Path(__file__).resolve().parent;sys.path.insert(0,str(ROOT/'scripts'))
spec=spec_from_file_location('server_boundary_builder',ROOT/'scripts/build-server-boundaries.py');builder=module_from_spec(spec);spec.loader.exec_module(builder)
config=json.loads((HERE/'app.json').read_text())
if config['profile']!='server-boundaries' or config['namespace']!='dashboard_model' or config['maxWasmPages']!=256:raise SystemExit('Unsupported dashboard profile configuration')
expected={'source':'App.gsx','functions':'Functions.gsx','serverFunctions':'Server.gsx','support':'capabilities.goose','output':'build/apps/dashboard','publicWasm':'build/public/apps/dashboard/app.wasm'}
if any(config.get(key)!=value for key,value in expected.items()):raise SystemExit('This sample supports only the declared dashboard source/output paths')
files=['App.gsx','Charts.gsx','Functions.gsx','Server.gsx','capabilities.goose','Backend.goose','Main.goose','Main.build','app.json','build.py','README.md','style.css']
if config.get('exampleFiles')!=files:raise SystemExit('Dashboard exampleFiles must list the exact supported application files')
builder.build('dashboard')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o','build/apps/dashboard/dashboard',str(HERE/'Main.goose')],cwd=ROOT,check=True)
paths=[*(HERE/p for p in config['exampleFiles']),ROOT/'scripts/build-server-boundaries.py',ROOT/'packages/server/transport.c']
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
outputs=[ROOT/'build/apps/dashboard/dashboard',ROOT/config['publicWasm']]
(ROOT/'build/apps/dashboard/build-manifest.json').write_text(json.dumps({'version':1,'name':config['name'],'profile':config['profile'],'sourcesSha256':{str(p.relative_to(ROOT)):digest(p) for p in paths},'outputsSha256':{str(p.relative_to(ROOT)):digest(p) for p in outputs}},indent=2)+'\n')
print('Run from checkout root: build/apps/dashboard/dashboard 5590')
