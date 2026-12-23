#!/usr/bin/env python3
"""Focused B005 Show/Errored compiler and native/Wasm lifecycle proof."""
from pathlib import Path
import importlib.util
import subprocess

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('loading_builder', ROOT / 'scripts/build-loading.py')
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
out = ROOT / 'build/show-errored'
builder.build('ShowErrored.gsx', out, 'show_errored_model', 'show_errored_support', 'show-errored', 'show-errored')
(out / 'conformance.goose').write_text((ROOT / 'tests/fixtures/loading/show_errored.goose').read_text())
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(out / 'conformance'), str(out / 'conformance.goose')], cwd=ROOT, check=True)
native = subprocess.run([str(out / 'conformance')], cwd=ROOT, capture_output=True, text=True, check=True)
assert native.stdout == 'PASS Show membership inside Errored routes failure through the active branch\n', native.stdout
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool / 'bin/goosew'), str(out / 'conformance.goose'), '--stdlib', str(tool / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(out / 'conformance.wasm')], cwd=ROOT, check=True)
subprocess.run(['node', '-e', "const fs=require('fs');const {createGooseImports}=require('./packages/browser/vendor/runtime.js');const {createMemoryAccess}=require('./packages/browser/vendor/memory.js');const memory={memory:null,memory64:false,reserve:null};let out='';const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>out+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});const i=new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync('build/show-errored/conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected arg');},gs_os_write_file:()=>{throw Error('unexpected write');}}});memory.memory=i.exports.memory;memory.reserve=i.exports['goose.reserve'];i.exports._start();if(out!==\"PASS Show membership inside Errored routes failure through the active branch\\n\")throw Error(out);"], cwd=ROOT, check=True)
print('B005 Show/Errored native/Wasm proof passed')
