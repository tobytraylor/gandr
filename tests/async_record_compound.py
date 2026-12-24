#!/usr/bin/env python3
"""B004 compound i64 record-field mutation source/native/Wasm proof.

The proof runs native and executed O2 Wasm by default; GANDR_PREPARE_ONLY=1
keeps only source/diagnostic preparation for compiler integration.
"""
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import re

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_RECORD_COMPOUND_OUT", ROOT / "build/async-record-compound"))
SOURCE = ROOT / "examples/async_records/CompoundRecord.gsx"
OUT.mkdir(parents=True, exist_ok=True)

def run_compile(source: Path, namespace: str, destination: Path, diagnostics_json: bool = False):
    command = [
        str(ROOT / "scripts/gsxc"), str(source), "--async",
        "--support", str(ROOT / "examples/async/capabilities.goose"),
        "--namespace", namespace, "--out", str(destination),
    ]
    if diagnostics_json:
        command += ["--diagnostics", "json"]
    return subprocess.run(command, cwd=ROOT, text=True, capture_output=True)

def snapshot_tree(root: Path):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in root.rglob("*") if p.is_file()}

result = run_compile(SOURCE, "compound_record_model", OUT / "generated")
assert result.returncode == 0, result.stdout + result.stderr
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["profile"] == "scalar-async", manifest
assert manifest["root"] == "App", manifest
assert (OUT / "generated/client.goose").exists()

source_sha = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
(OUT / "source.sha256").write_text(json.dumps({"file": source_sha, "manifest": manifest["sourceSha256"]}, indent=2) + "\n")
declared = re.findall(r"(?m)^(?:extern )?async fn ([A-Za-z_][A-Za-z0-9_]*)\s*\(", SOURCE.read_text())
function_ids = {name: index for index, name in enumerate(declared)}
assert declared == ["fetchNumber", "loadProfile", "App", "Repeat", "Snapshot", "Immediate"], declared
(OUT / "function-ids.json").write_text(json.dumps(function_ids, indent=2) + "\n")
generated_text = (OUT / "generated/compound_record_model.goose").read_text()
app_step = re.search(rf"fn step_{function_ids['App']}\(m:Program&,slot:i64\) \{{(.*?)(?=\nfn step_|\nconst DEFAULT)", generated_text, re.S)
assert app_step, "generated App step missing"
root_slots = sorted({int(slot) for slot in re.findall(r"m\.frames\[slot\]\.values\[(\d+)\]=__mut_", app_step.group(1))})
assert len(root_slots) == 1, root_slots
root_dispatch = re.search(r"fn begin\(argument:i64.*?begin_function\((\d+),argument", generated_text, re.S)
assert root_dispatch and int(root_dispatch.group(1)) == function_ids["App"]
assert manifest["dependencies"] == []
assert manifest["sourceSha256"] == hashlib.sha256(b"async-modules-v1\n" + SOURCE.read_bytes()).hexdigest()

with tempfile.TemporaryDirectory(prefix="gandr-compound-record-negative-") as temp:
    work = Path(temp)
    before = snapshot_tree(OUT / "generated")
    cases = {
        "bool": "struct P { active:bool } async fn App()->i64 { var p= P { active:true }; p.active += true; return 0; }\n",
        "string": 'struct P { label:string } async fn App()->i64 { var p= P { label:"x" }; p.label += "y"; return 0; }\n',
        "record": "struct C { n:i64 } struct P { child:C } async fn App()->i64 { var p=P { child:C { n:1 } }; p.child += C { n:2 }; return 0; }\n",
        "immutable": "struct P { n:i64 } async fn App()->i64 { let p=P { n:1 }; p.n += 1; return p.n; }\n",
        "unknown": "struct P { n:i64 } async fn App()->i64 { var p=P { n:1 }; p.missing += 1; return p.n; }\n",
        "unawaited": "extern async fn fetchNumber(id:i64)->i64; struct P { n:i64 } async fn App(id:i64)->i64 { var p=P { n:1 }; p.n += fetchNumber(id); return p.n; }\n",
    }
    diagnostics = {}
    for name, text in cases.items():
        path = work / (name + ".gsx")
        path.write_text(text)
        negative_out = OUT / "generated"
        before_negative = snapshot_tree(negative_out)
        source_before = path.read_bytes()
        rejected = run_compile(path, "compound_record_model", negative_out, diagnostics_json=True)
        assert rejected.returncode != 0, name + " was admitted unexpectedly"
        diagnostics[name] = json.loads(rejected.stdout)
        assert snapshot_tree(negative_out) == before_negative, name + " changed output on rejection"
        assert path.read_bytes() == source_before, name + " changed authored source"
    assert diagnostics["bool"]["message"] == "record field += requires an i64 leaf"
    assert diagnostics["string"]["message"] == "record field += requires an i64 leaf"
    assert diagnostics["record"]["message"] == "record field += requires an i64 leaf"
    assert diagnostics["immutable"]["message"] == "only var locals may be reassigned"
    assert diagnostics["unknown"]["message"] == "unknown record field missing"
    assert diagnostics["unawaited"]["message"] == "mutable record field async assignments require await"
    for name in ("bool", "string", "record", "immutable", "unawaited"):
        location = diagnostics[name]["location"]
        assert Path(location["file"]).resolve() == (work / (name + ".gsx")).resolve()
        assert location["line"] == 1 and location["column"] > 0
        assert location["columnUnit"] == "unicode-codepoint"
        assert diagnostics[name]["excerpt"]["text"]
    assert diagnostics["unknown"]["location"] is None
    assert snapshot_tree(OUT / "generated") == before
    (OUT / "negative-diagnostics.json").write_text(json.dumps(diagnostics, indent=2) + "\n")

if os.environ.get("GANDR_PREPARE_ONLY") == "1":
    print("PASS compound record source/manifest/negative preparation")
    raise SystemExit(0)

generated = OUT / "generated/compound_record_model.goose"
package = OUT / "compound_record_model"
package.mkdir(exist_ok=True)
shutil.copy2(generated, package / generated.name)
(package / "async_support.goose").write_text((OUT / "generated/async_support.goose").read_text())
fixture = OUT / "conformance.goose"
fixture.write_text((r'''import std;
import compound_record_model from "./compound_record_model";
import async_tasks from "__TASKS__";
import async_tasks.async_values;
namespace q = async_tasks; namespace av = async_values;
fn gather(m: compound_record_model::Program&, out:q::Work[>..]&) { out.clear(); loop { let item,ok=q::take_work(m.scope); if !ok { break; } out.push(item); } }
fn finish(m: compound_record_model::Program&, item:q::Work, value:i64) { var body:u8[>..]=[]; format(body,value); assert(compound_record_model::complete(m,item.ticket,200,body)); }
fn main() {
 var work:q::Work[>..]=[];
 var app=compound_record_model::begin_function(APP_ID,2); gather(app,work); assert(work.len==1&&work[0].kind==q::START&&work[0].request.key==2); finish(app,work[0],10); gather(app,work); assert(work.len==1&&work[0].request.key==3); finish(app,work[0],20); gather(app,work); assert(work.len==1&&work[0].request.key==4); finish(app,work[0],30); assert(app.outcome.status==q::SUCCEEDED&&app.outcome.value==2032443); print("APP 2032443");
 var repeat=compound_record_model::begin_function(REPEAT_ID,2); gather(repeat,work); assert(work.len==1&&work[0].request.key==2); finish(repeat,work[0],10); gather(repeat,work); assert(work.len==1&&work[0].request.key==3); finish(repeat,work[0],20); assert(repeat.outcome.status==q::SUCCEEDED&&repeat.outcome.value==32); print("REPEAT 32");
 var snap=compound_record_model::begin_function(SNAPSHOT_ID,2); gather(snap,work); assert(work.len==1&&work[0].request.key==2); finish(snap,work[0],10); assert(snap.outcome.status==q::SUCCEEDED&&snap.outcome.value==20313); print("SNAPSHOT 20313");
 var immediate=compound_record_model::begin_function(IMMEDIATE_ID,2); assert(immediate.outcome.status==q::SUCCEEDED&&immediate.outcome.value==20361); print("IMMEDIATE 20361");
 var cancelled=compound_record_model::begin_function(APP_ID,2); gather(cancelled,work); let stale=work[0].ticket; compound_record_model::dispose(cancelled); assert(!compound_record_model::complete(cancelled,stale,200,"10")); print("CANCEL STALE");
 var rollback=compound_record_model::begin_function(APP_ID,2); gather(rollback,work); finish(rollback,work[0],10); gather(rollback,work); let root_before=rollback.frames[0].values[APP_ROOT_SLOT]; let count_before=rollback.payloads.count; let used_before=rollback.payloads.used; while rollback.payloads.count<63 { assert(av::object(rollback.payloads,99,[0])>0); } let filled_count=rollback.payloads.count; let filled_used=rollback.payloads.used; let before_objects=rollback.payloads.objects; let before_bytes=rollback.payloads.bytes; assert(compound_record_model::complete(rollback,work[0].ticket,200,"20")); assert(rollback.outcome.status==q::FAILED&&rollback.outcome.error.kind==q::CAPACITY); assert(rollback.frames[0].values[APP_ROOT_SLOT]==root_before&&rollback.payloads.count==filled_count&&rollback.payloads.used==filled_used&&count_before>0&&used_before>0); let child_before=av::member(rollback.payloads,root_before,101,1); assert(av::member(rollback.payloads,root_before,101,0)==12&&av::member(rollback.payloads,child_before,100,0)==3); let old_label=av::get_text(rollback.payloads,av::member(rollback.payloads,child_before,100,2)); assert(av::view(old_label)=="old π 🪿"); for i in filled_count { assert(rollback.payloads.objects[i].typ==before_objects[i].typ&&rollback.payloads.objects[i].count==before_objects[i].count); for j in before_objects[i].count { assert(rollback.payloads.objects[i].cells[j]==before_objects[i].cells[j]); } } for i in filled_used { assert(rollback.payloads.bytes[i]==before_bytes[i]); } print("ROLLBACK CAPACITY");
}
''').replace("__TASKS__", str(ROOT / "packages/runtime/tasks")).replace("APP_ID", str(function_ids["App"])).replace("APP_ROOT_SLOT", str(root_slots[0])).replace("REPEAT_ID", str(function_ids["Repeat"])).replace("SNAPSHOT_ID", str(function_ids["Snapshot"])).replace("IMMEDIATE_ID", str(function_ids["Immediate"])) )
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
(OUT / "native.txt").write_text(native_output)
assert native_output.strip().splitlines() == ["APP 2032443", "REPEAT 32", "SNAPSHOT 20313", "IMMEDIATE 20361", "CANCEL STALE", "ROLLBACK CAPACITY"], native_output
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(fixture), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_record_compound.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_RECORD_COMPOUND_OUT": str(OUT)}, check=True)
print("PASS compound record native/Wasm proof")
