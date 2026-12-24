#!/usr/bin/env python3
"""Foreign imported enum records across async turns and bounded payload failure."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-foreign-enum-records"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async_imports/ForeignEnumRecords.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(SOURCE), "--async", "--support", str(SUPPORT),
    "--namespace", "foreign_enum_records_model", "--out", str(OUT),
], cwd=ROOT, check=True)

fixture = OUT / "conformance.goose"
fixture.write_text('''import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import enum_record_bridge from "../../examples/async_imports";
import foreign_enum_records_model;
namespace q=async_tasks; namespace av=async_values;
fn start(m:foreign_enum_records_model::Program&) -> q::Work { let item,ok=q::take_work(m.scope); assert(ok && item.kind==q::START); return item; }
fn find_flat(m:foreign_enum_records_model::Program&) -> i64 { for i in m.payloads.count { let h=i+1; if foreign_enum_records_model::valid_record_0(m,h) { return h; } } return 0; }
fn find_wrapped(m:foreign_enum_records_model::Program&) -> i64 { for i in m.payloads.count { let h=i+1; if foreign_enum_records_model::valid_record_1(m,h) { return h; } } return 0; }
fn bad_tag(nested:bool) {
    var m=foreign_enum_records_model::begin(7); let first=start(m); var body:u8[>..]=[]; format(body,11);
    assert(foreign_enum_records_model::complete(m,first.ticket,200,body));
    var handle=find_flat(m);
    if nested { let parent=find_wrapped(m); assert(parent>0); handle=m.payloads.objects[parent-1].cells[0]; }
    assert(handle>0 && foreign_enum_records_model::valid_record_0(m,handle));
    m.payloads.objects[handle-1].cells[0]=99;
    let second=start(m); body.clear(); format(body,5);
    assert(foreign_enum_records_model::complete(m,second.ticket,200,body));
    assert(m.outcome.status==q::FAILED && m.outcome.error.kind==q::INVALID && m.outcome.value==0);
}
fn main() {
    var model=foreign_enum_records_model::begin(7);
    var first=start(model); assert(first.request.key==7); var body:u8[>..]=[]; format(body,11);
    assert(foreign_enum_records_model::complete(model,first.ticket,200,body));
    let flat=find_flat(model); let wrapped=find_wrapped(model); assert(flat>0 && wrapped>0);
    var second=start(model); assert(second.request.key==8); body.clear(); format(body,5);
    assert(foreign_enum_records_model::complete(model,second.ticket,200,body)); assert(model.outcome.status==q::SUCCEEDED);
    var rendered:u8[>..]=[]; foreign_enum_records_model::render(rendered,model);
    assert(rendered=="{\\"status\\":2,\\"error\\":0,\\"value\\":{\\"mode\\":1,\\"label\\":\\"π 🪿\\",\\"count\\":27}}");
    bad_tag(false); bad_tag(true);

    var full=foreign_enum_records_model::begin(7); first=start(full);
    assert(av::put_text(full.payloads,"kept")>0);
    while full.payloads.count < 63 { assert(av::object(full.payloads,99,[0])>0); }
    let before=full.payloads; let filled_count=before.count; let filled_used=before.used;
    body.clear(); format(body,11); assert(foreign_enum_records_model::complete(full,first.ticket,200,body));
    assert(full.outcome.status==q::FAILED && full.outcome.error.kind==q::CAPACITY);
    assert(full.payloads.count==filled_count && full.payloads.used==filled_used);
    for i in filled_count {
        assert(full.payloads.objects[i].typ==before.objects[i].typ && full.payloads.objects[i].count==before.objects[i].count);
        for j in 8 { assert(full.payloads.objects[i].cells[j]==before.objects[i].cells[j]); }
    }
    for i in filled_used { assert(full.payloads.bytes[i]==before.bytes[i]); }

    var stress=foreign_enum_records_model::begin_function(2,7);
    var stress_work=start(stress); assert(stress_work.request.key==7); body.clear(); format(body,11);
    assert(foreign_enum_records_model::complete(stress,stress_work.ticket,200,body));
    assert(stress.outcome.status==q::SUCCEEDED && stress.outcome.value==17);
    print("PASS foreign enum record native");
}
''')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True, check=True)
assert "PASS foreign enum record native" in run.stdout, run.stdout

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
const state={memory:null,memory64:false,reserve:null}; let output=""; const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_FOREIGN_ENUM_WASM)),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert.match(output,/PASS foreign enum record Wasm/); console.log(output.trim());
''')
subprocess.run(["node", str(OUT / "runner.mjs")], cwd=ROOT, env=dict(os.environ, GANDR_FOREIGN_ENUM_WASM=str(OUT / "conformance.wasm")), check=True)

with tempfile.TemporaryDirectory(prefix="gandr-foreign-enum-negative-", dir=ROOT / "build") as raw:
    folder = Path(raw); (folder / "enum_record_bridge").mkdir()
    (folder / "enum_record_bridge" / "enum_record_bridge.goose").write_bytes((ROOT / "examples/async_imports/enum_record_bridge.goose").read_bytes())
    bad = folder / "Bad.gsx"
    bad.write_text('''import enum_record_bridge from "./enum_record_bridge";
async fn App(id:i64)->i64 { let other=enum_record_bridge::OtherMode.cold; let value=enum_record_bridge::Profile { mode:other, label:"π", count:id }; return value.count; }
''')
    rejected = subprocess.run([
        str(ROOT / "scripts/gsxc"), str(bad), "--async", "--support", str(SUPPORT),
        "--namespace", "foreign_enum_records_negative", "--out", str(folder / "out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert rejected.returncode != 0 and "async record field initializer type mismatch" in rejected.stderr, rejected.stdout + rejected.stderr

    # Each rejected profile is independently valid before adding the same foreign module.
    action_functions = folder / "ActionFunctions.gsx"
    action_functions.write_text("// No shared declarations needed by the flat action.\n")
    profile_cases = [
        ("actions", 'fn App(){ signal response=0; return <form onSubmit={() => response=savePreferences("Toby","pro","email")}><button type="submit">Save</button><p>{response}</p></form>; }\n',
         ["--actions", "--functions", str(action_functions), "--server-functions", str(ROOT / "examples/actions/Server.gsx"), "--support", str(ROOT / "examples/actions/Backend.goose")]),
        ("collections", 'struct Row { id:i64 } fn rowKey(row:Row)->i64{return row.id;} fn App(){ signal rows:Row[>..]=[]; return <ul><For each={rows} keyed={rowKey}>{row => <li>{row.id}</li>}</For></ul>; }\n',
         ["--collections", "--support", str(ROOT / "packages/runtime/collections/collections_runtime.goose")]),
    ]
    for profile, source, flags in profile_cases:
        component = folder / (profile + ".gsx")
        target = folder / (profile + "-out")
        component.write_text(source)
        command = [str(ROOT / "scripts/gsxc"), str(component), *flags, "--namespace", "foreign_enum_records_profile", "--out", str(target), "--diagnostics", "json"]
        control = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
        assert control.returncode == 0, control.stdout + control.stderr
        before = {p.relative_to(target): p.read_bytes() for p in target.rglob("*") if p.is_file()}
        if profile == "actions":
            action_functions.write_text('import enum_record_bridge from "./enum_record_bridge";\n')
        else:
            component.write_text('import enum_record_bridge from "./enum_record_bridge";\n' + source)
        gated = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
        assert gated.returncode != 0 and not gated.stderr, (profile, gated.returncode, gated.stdout, gated.stderr)
        diagnostic = json.loads(gated.stdout)
        assert diagnostic["code"] == "GANDR-M026", diagnostic
        assert diagnostic["message"] == "imported enum record fields are unsupported in actions and collections", diagnostic
        assert diagnostic["help"]["path"] == "docs/diagnostics/GANDR-M026.md", diagnostic
        assert {p.relative_to(target): p.read_bytes() for p in target.rglob("*") if p.is_file()} == before

report = ROOT / os.environ.get("GANDR_TEST_RESULTS_DIR", "build") / "async-foreign-enum-records.json"
report.parent.mkdir(parents=True, exist_ok=True)
report.write_text(json.dumps({
    "native": True, "wasmExecuted": True, "awaits": 2,
    "record": "Profile { mode:Mode, label:u8[..16], count:i64 }",
    "wrapper": "Wrapper { profile:Profile, active:bool }",
    "expected": {"mode": 1, "label": "π 🪿", "count": 27},
    "collisionStress": "StressProfile mode/f0/label/count -> 17",
    "negativeChecks": ["flat enum tag99", "nested wrapper enum tag99", "capacity admission", "OtherMode nominal mismatch", "actions/collections foreign enum-record gates with valid controls and unchanged outputs"],
    "fullSuiteRun": False,
}, indent=2) + "\n")
print(run.stdout, end="")
