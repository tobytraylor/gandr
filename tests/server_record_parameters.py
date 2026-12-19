#!/usr/bin/env python3
"""Execute the canonical generated record-parameter RPC path native and Wasm."""
from pathlib import Path
import json, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/server-record-parameters"
OUT.mkdir(parents=True, exist_ok=True)
for path in OUT.iterdir():
    if path.is_file(): path.unlink()
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/server_functions/RecordParametersComponent.gsx"), "--async-view", "--functions", str(ROOT / "examples/server_functions/RecordParameters.gsx"), "--server-functions", str(ROOT / "examples/server_functions/RecordParametersServer.gsx"), "--support", str(ROOT / "examples/server_functions/capabilities.goose"), "--namespace", "record_rpc_model", "--out", str(OUT)], cwd=ROOT, check=True)
manifest = json.loads((OUT / "server-functions.json").read_text())
function = next(item["function"] for item in manifest["functions"] if item["name"] == "getProfile")
endpoint = next(item["url"] for item in manifest["functions"] if item["name"] == "getProfile")
record_type = next(record["type"] for record in manifest["records"] if record["name"] == "Profile")
source = (ROOT / "tests/fixtures/server_record_parameters.goose.in").read_text().replace("__ENDPOINT__", endpoint).replace("__TASKS__", str(ROOT / "packages/runtime/tasks")).replace("__RECORD_TYPE__", str(record_type)).replace("__FUNCTION__", str(function))
(OUT / "record-conformance.goose").write_text(source)
(OUT / "record-conformance.build").write_text('c_sources = ["record-host.c"];\n')
(OUT / "record-host.c").write_text('''#include <stdint.h>
int64_t r_now(void) { return 0; }
int r_get(void) { return 0; }
int r_timer(void) { return 0; }
int r_cancel(void) { return 1; }
int r_request_body(void) { return 0; }
int r_reply_type(void) { return 1; }
''')
native = OUT / "record-conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "record-conformance.goose")], cwd=ROOT, check=True)
native_result = subprocess.run([str(native)], cwd=ROOT, capture_output=True, text=True)
if native_result.returncode != 0:
    print(native_result.stdout, end=""); print(native_result.stderr, end=""); raise SystemExit(native_result.returncode)
print(native_result.stdout, end="")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm = OUT / "record-conformance.wasm"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "record-conformance.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
browser = OUT / "record-client.wasm"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(browser)], cwd=ROOT, check=True)
node = r'''
import fs from 'node:fs';
import {createGooseImports} from './packages/browser/vendor/runtime.js';
import {createMemoryAccess} from './packages/browser/vendor/memory.js';
const state={memory:null,memory64:false,reserve:null},memory=createMemoryAccess(state),output=[];
const goose=createGooseImports(memory,{writeStdout:b=>output.push(new TextDecoder().decode(b)),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const env={r_now:()=>0,r_get:()=>false,r_timer:()=>false,r_cancel:()=>true,r_request_body:()=>false,r_reply_type:()=>true};
const {instance}=await WebAssembly.instantiate(fs.readFileSync(process.argv[1]),{goose,env});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();process.stdout.write(output.join(''));
'''
wasm_result = subprocess.run(["node", "--input-type=module", "-e", node, str(wasm)], cwd=ROOT, capture_output=True, text=True, check=True)
print(wasm_result.stdout, end="")
assert wasm_result.stdout == native_result.stdout
print("PASS identical native and Wasm record request/dispatch/completion results")
