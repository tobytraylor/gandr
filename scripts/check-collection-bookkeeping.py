#!/usr/bin/env python3
"""Run collection key-table and text conformance in native ASan/UBSan and Wasm."""
from pathlib import Path
import hashlib
import json
import os
import shlex
import shutil
import subprocess

root=Path(__file__).resolve().parents[1]
out=root/'build/collection_bookkeeping_checks';out.mkdir(parents=True,exist_ok=True)
for source,target in [('packages/runtime/collections/bookkeeping_checks.goose','checks.goose'),('packages/runtime/collections/collections_runtime.goose','collections_runtime.goose')]:shutil.copy2(root/source,out/target)
(out/'host.c').write_text('''#include <stdint.h>
typedef struct { const uint8_t *data; int64_t len; } Bytes;
void host_collection_remove(int32_t slot, int64_t generation) {}
void host_collection_remove_many(Bytes packet) {}
void host_collection_clear(int64_t generation, int32_t count) {}
''')
(out/'checks.build').write_text('c_sources = ["host.c"];\n')
cc=shutil.which('gcc')
if not cc:raise SystemExit('GCC is required for native sanitizers')
wrapper=out/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shlex.quote(cc)+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
subprocess.run([str(root/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(out/'checks-asan'),str(out/'checks.goose')],cwd=root,check=True)
env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
native=subprocess.run([str(out/'checks-asan')],cwd=root,env=env,text=True,capture_output=True,check=True)
assert not native.stderr,native.stderr
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(out/'checks.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','2048','-o',str(out/'checks.wasm')],cwd=root,check=True)
wasm=subprocess.check_output(['node','--input-type=module','-e','''
import fs from 'node:fs';
import {createGooseImports} from './packages/browser/vendor/runtime.js';
import {createMemoryAccess} from './packages/browser/vendor/memory.js';
const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);
const env={host_collection_remove(){},host_collection_remove_many(){},host_collection_clear(){}};
const {instance}=await WebAssembly.instantiate(fs.readFileSync('build/collection_bookkeeping_checks/checks.wasm'),{goose:createGooseImports(mem,{writeStdout:b=>process.stdout.write(b),writeStderr:b=>process.stderr.write(b)}),env});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
'''],cwd=root,text=True)
assert wasm==native.stdout,(native.stdout,wasm)
checks=[line.removeprefix('PASS ') for line in wasm.splitlines() if line.startswith('PASS ')]
assert len(checks)==9 and int(wasm.splitlines()[-1])==9
for name in checks:print('PASS native ASan/UBSan + Wasm:',name)
(root/'results/collection-bookkeeping-checks.json').write_text(json.dumps({'checks':checks,'targets':['native ASan/UBSan','Wasm Node'],'leakSanitizer':'Disabled under the existing environment; not a leak-free claim.','runtimeSha256':hashlib.sha256((out/'collections_runtime.goose').read_bytes()).hexdigest()},indent=2)+'\n')
