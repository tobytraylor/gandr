#!/usr/bin/env python3
from pathlib import Path
import subprocess,importlib.util,sys,json
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'scripts'));spec=importlib.util.spec_from_file_location('forms_builder',ROOT/'scripts/build-forms.py');b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b);manifest=b.build();assert manifest['format']==17
out=ROOT/'build/forms';(out/'conformance.goose').write_text((ROOT/'tests/fixtures/forms/conformance.goose').read_text())
subprocess.run(['scripts/goose','build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=ROOT,check=True)
r=subprocess.run([str(out/'conformance'),str(out/'ready.bin')],cwd=ROOT,capture_output=True,text=True);(out/'native-output.txt').write_text(r.stdout+r.stderr);print(r.stdout,end='');assert r.returncode==0,r.stderr
subprocess.run([str(b.TOOL/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(b.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=ROOT,check=True)
(out/'checks.json').write_text(json.dumps({'cases':len(r.stdout.strip().splitlines()),'native':True,'wasmBuilt':True,'fullSuiteRun':False,'additionalHardening':'B150'},indent=2)+'\n')
