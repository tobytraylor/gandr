#!/usr/bin/env python3
"""Focused copy-on-write mutable record field proof."""
from pathlib import Path
import os, subprocess, tempfile
ROOT = Path(__file__).resolve().parents[1]
out = ROOT / "build/async-record-mutation"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async_records/MutableRecord.gsx"), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "mutable_record_model", "--out", str(out)], cwd=ROOT, check=True)
with tempfile.TemporaryDirectory(prefix="gandr-record-field-negative-") as directory:
    bad = Path(directory) / "Bad.gsx"
    bad.write_text("extern async fn fetchNumber(id:i64)->i64;\nstruct Profile { score:i64 }\nasync fn load()->Profile { return Profile { score:1 }; }\nasync fn App(id:i64)->i64 { var person=await load(); person.score=fetchNumber(id); return person.score; }\n")
    rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--out", str(Path(directory) / "out")], cwd=ROOT, text=True, capture_output=True)
    assert rejected.returncode != 0 and "require await" in rejected.stderr, rejected.stderr
fixture = out / "fixture.goose"
fixture.write_text('''import std; import async_tasks from "../../packages/runtime/tasks"; import async_tasks.async_values; namespace av=async_values; import mutable_record_model;
namespace q=async_tasks;
fn starts(m: mutable_record_model::Program&, out:q::Work[>..]&) { out.clear(); loop { let item,ok=q::take_work(m.scope); if !ok { break; } if item.kind==q::START { out.push(item); } } }
fn finish(m: mutable_record_model::Program&, item:q::Work, value:i64) { var body:u8[>..]=[]; format(body,value); assert(mutable_record_model::complete(m,item.ticket,200,body)); }
fn main() {
    var model=mutable_record_model::begin_function(1,42); mutable_record_model::advance(model,0); print(model.outcome.status); print(model.outcome.value);
    var snapshot=mutable_record_model::begin_function(2,42); mutable_record_model::advance(snapshot,0); print(snapshot.outcome.status); print(snapshot.outcome.value);
    var text=mutable_record_model::begin_function(3,42); mutable_record_model::advance(text,0); var value=av::get_text(text.payloads,text.outcome.value); assert(av::view(value)=="new");
    var awaited=mutable_record_model::begin_function(6,41); var work:q::Work[>..]=[]; starts(awaited,work); assert(work.len==1 && awaited.outcome.status==q::PENDING); finish(awaited,work[0],41); assert(awaited.outcome.status==q::SUCCEEDED && awaited.outcome.value==42);
    var rollback=mutable_record_model::begin_function(7,41); starts(rollback,work); assert(work.len==1 && rollback.outcome.status==q::PENDING); let initial_count=rollback.payloads.count; while rollback.payloads.count < 63 { assert(av::object(rollback.payloads,99,[0])>0); } let before_count=rollback.payloads.count; let before_used=rollback.payloads.used; let before_objects=rollback.payloads.objects; let before_bytes=rollback.payloads.bytes; var old_text_handle:i64=0; for i in before_count { let candidate=i+1; if av::valid_text_handle(rollback.payloads,candidate) { let candidate_text=av::get_text(rollback.payloads,candidate); if av::view(candidate_text)=="old" { old_text_handle=candidate; } } } assert(old_text_handle>0 && initial_count<before_count); finish(rollback,work[0],41); assert(rollback.outcome.status==q::FAILED && rollback.outcome.error.kind==q::CAPACITY); assert(rollback.payloads.count==before_count && rollback.payloads.used==before_used); for i in before_count { assert(rollback.payloads.objects[i].typ==before_objects[i].typ && rollback.payloads.objects[i].count==before_objects[i].count); for j in before_objects[i].count { assert(rollback.payloads.objects[i].cells[j]==before_objects[i].cells[j]); } } for i in before_used { assert(rollback.payloads.bytes[i]==before_bytes[i]); } let retained_text=av::get_text(rollback.payloads,old_text_handle); assert(av::view(retained_text)=="old");
    var nested=mutable_record_model::begin_function(9,42); assert(nested.outcome.status==q::SUCCEEDED && nested.outcome.value==43);
    var exhausted=mutable_record_model::begin_function(4,42); mutable_record_model::advance(exhausted,0); assert(exhausted.outcome.status==3 && exhausted.outcome.error.kind==6);
}
''')
native = out / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
assert run.returncode == 0, run.stdout + run.stderr
print(run.stdout, end="")
assert run.stdout.strip().splitlines()[-4:] == ["2", "42", "2", "1"]
wasm_source = out / "wasm_fixture.goose"
wasm_source.write_text(fixture.read_text().replace('assert(av::view(value)=="new");', 'assert(av::view(value)=="new"); print("PASS mutable record field Wasm");'))
subprocess.run([str(tool / "bin/goosew"), str(wasm_source), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(out / "probe.wasm")], cwd=ROOT, check=True)
env = dict(os.environ, GANDR_ASYNC_RECORD_MUTATION_OUT=str(out))
subprocess.run(["node", str(ROOT / "tests/async_record_mutation.mjs")], cwd=ROOT, env=env, check=True)
print("PASS mutable record field source compiles with copy-on-write lowering")
