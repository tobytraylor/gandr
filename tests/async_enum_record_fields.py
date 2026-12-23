#!/usr/bin/env python3
"""Standalone async record results with imported nominal enum fields."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-enum-record-fields"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async_records/EnumFields.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(SOURCE), "--async", "--support", str(SUPPORT),
    "--namespace", "enum_record_fields_model", "--out", str(OUT),
], cwd=ROOT, check=True)

fixture = OUT / "conformance.goose"
fixture.write_text('''import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import enum_modes from "../../examples/async_records";
import enum_record_fields_model;
namespace q=async_tasks;
namespace av=async_values;
fn take_start(m:enum_record_fields_model::Program&) -> q::Work {
    let item,ok=q::take_work(m.scope); assert(ok && item.kind==q::START); return item;
}
fn main() {
    var model=enum_record_fields_model::begin(7);
    var first=take_start(model);
    assert(first.request.key==7 && model.outcome.status==q::PENDING);
    var body:u8[>..]=[]; format(body,11);
    assert(enum_record_fields_model::complete(model,first.ticket,200,body));
    var second=take_start(model);
    assert(second.request.key==11 && model.outcome.status==q::PENDING);
    body.clear(); format(body,5);
    assert(enum_record_fields_model::complete(model,second.ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED);
    var rendered:u8[>..]=[]; enum_record_fields_model::render(rendered,model);
    assert(rendered=="{\\"status\\":2,\\"error\\":0,\\"value\\":{\\"mode\\":1,\\"label\\":\\"π 🪿\\",\\"count\\":11}}");
    assert(enum_record_fields_model::valid_record_0(model,model.outcome.value));
    var encoded:u8[>..]=[];
    assert(enum_record_fields_model::encode_record_0(encoded,model,model.outcome.value));
    assert(encoded=="1\\n7:π 🪿\\n11\\n");
    var reader=av::Reader{}; let decoded,decoded_ok=enum_record_fields_model::decode_record_0(model,reader,encoded);
    assert(decoded_ok && enum_record_fields_model::valid_record_0(model,decoded));
    var bad_bytes:u8[>..]=[]; bad_bytes.append("99\\n7:π 🪿\\n11\\n");
    var bad_reader=av::Reader{}; let bad_decoded,bad_ok=enum_record_fields_model::decode_record_0(model,bad_reader,bad_bytes);
    assert(!bad_ok && bad_decoded==0);
    var bad_input=enum_record_fields_model::empty(); var input_reader=av::Reader{}; let bad_handle,bad_handle_ok=enum_record_fields_model::decode_record_0(bad_input,input_reader,encoded);
    assert(bad_handle_ok); bad_input.payloads.objects[bad_handle-1].cells[0]=99;
    assert(!enum_record_fields_model::valid_record_0(bad_input,bad_handle));
    var rejected_bytes:u8[>..]=[]; assert(!enum_record_fields_model::encode_record_0(rejected_bytes,bad_input,bad_handle));
    assert(rejected_bytes.len==0);
    var malformed=enum_record_fields_model::begin_arguments(2,[bad_handle],0,30000,bad_input.payloads);
    assert(malformed.outcome.status==q::FAILED && malformed.outcome.error.kind==q::INVALID);
    print("PASS async imported enum record native");
}
''')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True, check=True)
assert "PASS async imported enum record native" in run.stdout, run.stdout

wasm_fixture = OUT / "wasm_conformance.goose"
wasm_fixture.write_text(fixture.read_text().replace("native", "Wasm"))
subprocess.run([
    str(TOOL / "bin/goosew"), str(wasm_fixture), "--stdlib", str(TOOL / "stdlib-web"),
    "-O2", "-o", str(OUT / "conformance.wasm"),
], cwd=ROOT, check=True)
(OUT / "runner.mjs").write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../packages/browser/vendor/memory.js";
const state={memory:null,memory64:false,reserve:null}; let output="";
const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_ENUM_RECORD_WASM)),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert.match(output,/PASS async imported enum record Wasm/); console.log(output.trim());
''')
subprocess.run(["node", str(OUT / "runner.mjs")], cwd=ROOT, env=dict(os.environ, GANDR_ENUM_RECORD_WASM=str(OUT / "conformance.wasm")), check=True)

with tempfile.TemporaryDirectory(prefix="gandr-enum-record-negative-", dir=ROOT / "build") as raw:
    folder = Path(raw)
    (folder / "enum_modes.goose").write_bytes((ROOT / "examples/async_records/enum_modes.goose").read_bytes())
    bad = folder / "Bad.gsx"
    bad.write_text(SOURCE.read_text().replace("mode: enum_modes::Mode.cold", "mode: enum_modes::OtherMode.cold", 1))
    rejected = subprocess.run([
        str(ROOT / "scripts/gsxc"), str(bad), "--async", "--support", str(SUPPORT),
        "--namespace", "enum_record_fields_negative", "--out", str(folder / "out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert rejected.returncode != 0 and "async record field initializer type mismatch" in rejected.stderr, rejected.stdout + rejected.stderr

    foreign_component = folder / "ForeignComponent.gsx"
    (folder / "enum_record_helpers.goose").write_bytes((ROOT / "examples/async_imports/enum_record_helpers.goose").read_bytes())
    foreign_component.write_text('''import enum_record_helpers from "./enum_record_helpers";
fn App() {
    signal seed = 1;
    signal profile = loadProfile(seed);
    return <p>{profile.count}</p>;
}
''')
    foreign_functions = folder / "ForeignFunctions.gsx"
    foreign_functions.write_text('''import enum_record_helpers from "./enum_record_helpers";
async fn loadProfile(id:i64)->enum_record_helpers::Profile {
    return enum_record_helpers::makeProfile(id);
}
''')
    foreign_gated = subprocess.run([
        str(ROOT / "scripts/gsxc"), str(foreign_component), "--async-view", "--functions", str(foreign_functions), "--support", str(SUPPORT),
        "--out", str(folder / "foreign-out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert foreign_gated.returncode != 0 and "imported enum record fields are unsupported in async-view" in foreign_gated.stderr, foreign_gated.stdout + foreign_gated.stderr

report = ROOT / os.environ.get("GANDR_TEST_RESULTS_DIR", "build") / "async-enum-record-fields.json"
report.parent.mkdir(parents=True, exist_ok=True)
report.write_text(json.dumps({
    "native": True, "wasmExecuted": True,
    "record": "Profile { mode:enum_modes::Mode, label:string, count:i64 }",
    "awaits": 2, "enumMutation": "cold -> warm", "unicode": "π 🪿",
    "negativeChecks": ["nominal OtherMode mismatch", "foreign enum-record async-view gate", "invalid tag validation/decode/encode/host admission"],
    "authoredAsyncView": "admitted by the profile gate; foreign imported enum records remain gated",
    "fullSuiteRun": False,
}, indent=2) + "\n")
print(run.stdout, end="")
