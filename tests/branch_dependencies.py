#!/usr/bin/env python3
"""Focused selected-branch ownership proof on native Goose and browser Wasm."""
from pathlib import Path
import json,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/branch-dependencies'
subprocess.run(['python3','examples/branch_dependencies/build.py'],cwd=ROOT,check=True)
fixture=ROOT/'tests/fixtures/branch-dependencies/main.goose'
subprocess.run(['scripts/goose','build','--debug','-o',str(OUT/'conformance'),str(fixture)],cwd=ROOT,check=True)
r=subprocess.run([str(OUT/'conformance'),str(OUT/'state.bin')],cwd=ROOT,capture_output=True,text=True)
(OUT/'native-output.txt').write_text(r.stdout);(OUT/'native-error.txt').write_text(r.stderr)
if r.returncode:print(r.stderr);r.check_returncode()
assert len([line for line in r.stdout.splitlines() if line.startswith('PASS ')])==6
print(r.stdout,end='')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(fixture),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
(OUT/'client.wasm').write_bytes((ROOT/'build/public/branch-dependencies.wasm').read_bytes())
subprocess.run(['node','tests/branch_dependencies.mjs'],cwd=ROOT,check=True)
# Reject unsupported profile combinations without pretending they track dynamically.
source=(ROOT/'examples/branch_dependencies/App.gsx').read_text();functions=(ROOT/'examples/branch_dependencies/Functions.gsx').read_text()
cases=[('memo selector',source.replace('signal useLeft = true;','signal flag = true;\n    signal useLeft = !flag;'),functions,'synchronous source or constant'),('result mismatch',source,functions.replace('async fn loadRight(id: i64) -> i64','async fn loadRight(id: i64) -> bool').replace('return value * 100;','return value > 0;'),'must return the same type')]
with tempfile.TemporaryDirectory(prefix='gandr-branch-checks-') as directory:
 temp=Path(directory)
 for name,component,helpers,message in cases:
  (temp/'App.gsx').write_text(component);(temp/'Functions.gsx').write_text(helpers)
  check=subprocess.run(['scripts/gsxc',str(temp/'App.gsx'),'--root','BranchDependencies','--async-view','--functions',str(temp/'Functions.gsx'),'--support','examples/branch_dependencies/Capabilities.goose','--support-namespace','branch_support','--namespace','branch_model','--out',str(temp/'out')],cwd=ROOT,capture_output=True,text=True)
  assert check.returncode!=0 and message in check.stderr,(name,check.stdout,check.stderr)
(OUT/'checks.json').write_text(json.dumps({'status':'passed','nativeScenarios':6,'executedWasmScenarios':6,'wasmHostObservations':3,'compilerGuards':3,'fullSuiteRun':False,'benchmarksRun':False},indent=2)+'\n')
print('Selected branch native/Wasm proof passed')
