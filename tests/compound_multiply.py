#!/usr/bin/env python3
"""Compound integer updates through the existing native and Wasm fixture."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_MULTIPLY_OUT", ROOT / "build/compound-multiply")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
SOURCES = [ROOT / "examples/reactivity/CompoundMultiply.gsx", ROOT / "examples/async_records/Multiply.gsx"]
COMPILER = ROOT / "scripts/gsxc"


def compile_source(path, mode, machine=False):
    command = [str(COMPILER), str(path), "--out", str(OUT / mode),
               "--namespace", "multiply_" + mode]
    if mode == "async":
        command += ["--async", "--support", str(ROOT / "examples/async/capabilities.goose")]
    if machine:
        command += ["--diagnostics", "json"]
    return subprocess.run(command, cwd=ROOT, env=ENV, text=True, capture_output=True)


for mode, source in zip(("sync", "async"), SOURCES):
    result = compile_source(source, mode)
    assert result.returncode == 0, result.stdout + result.stderr

# The launcher has already produced the checked compiler for this run. Reuse
# it for rejection cases without repeating launcher/bootstrap preparation.
COMPILER = ROOT / "build/gsxc"

names = re.findall(r"(?:extern\s+)?async\s+fn\s+(\w+)", SOURCES[1].read_text())
immediate_id = names.index("Immediate")
fixture = OUT / "conformance.goose"
fixture.write_text('''import std;
import multiply_sync from "./sync";
import multiply_async from "./async";
import async_tasks from "__RUNTIME__";
namespace q = async_tasks;
fn main() {
    var s=multiply_sync::initial(); var writes=multiply_sync::Writes{};
    assert(s.v0==2 && s.v1==4 && s.v2.factor==3);
    multiply_sync::stage(s,writes,0,multiply_sync::commit);
    assert(s.v0==2 && writes.p0==12 && writes.p2.factor==36);
    multiply_sync::commit(s,writes);
    assert(multiply_sync::valid(s) && s.v0==12 && s.v1==24 && s.v2.factor==36);
    print("PASS queued scalar and sequential draft multiplication");
    multiply_sync::stage(s,writes,1,multiply_sync::commit);
    assert(s.v0==12 && writes.p0==4 && writes.p2.factor==2);
    multiply_sync::commit(s,writes);
    assert(multiply_sync::valid(s) && s.v0==4 && s.v1==8 && s.v2.factor==2);
    print("PASS queued division/remainder and sequential draft updates");
    var m=multiply_async::begin(2); var starts:i64=0;
    loop {
        let work,ok=q::take_work(m.scope); if !ok { break; }
        if work.kind!=q::START { assert((work.kind==q::CANCEL_SCOPE || work.kind==q::CANCEL) && m.outcome.status==q::SUCCEEDED); continue; }
        starts++;
        var body:u8[>..]=[]; format(body,work.request.key);
        assert(multiply_async::complete(m,work.ticket,200,body));
    }
    assert(starts==2 && m.outcome.status==q::SUCCEEDED && m.outcome.value==__EXPECTED__);
    var plain=multiply_async::begin_function(__IMMEDIATE__,2);
    assert(plain.outcome.status==q::SUCCEEDED && plain.outcome.value==1210);
    print("PASS awaited scalar and nested record multiplication with snapshots");
}
'''.replace("__RUNTIME__", str(ROOT / "packages/runtime/tasks")).replace("__EXPECTED__", "4039").replace("__IMMEDIATE__", str(immediate_id)))
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)],
               cwd=ROOT, env=ENV, check=True)
result = subprocess.run([str(native)], cwd=ROOT, env=ENV, text=True, capture_output=True)
(OUT / "native.txt").write_text(result.stdout)
(OUT / "native.stderr").write_text(result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm = OUT / "conformance.wasm"
subprocess.run([str(tool / "bin/goosew"), str(fixture), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "-o", str(wasm)], cwd=ROOT, env=ENV, check=True)
subprocess.run(["node", str(ROOT / "tests/wasm_stdout_parity.mjs"), str(wasm), str(OUT / "native.txt")],
               cwd=ROOT, env=ENV, check=True)

def snapshot():
    return {str(p.relative_to(OUT)): hashlib.sha256(p.read_bytes()).hexdigest()
            for mode in ("sync", "async") for p in (OUT / mode).rglob("*") if p.is_file()}

before = snapshot()
for mode, text, expected in [
    ("sync", SOURCES[0].read_text().replace("signal count = 2", "signal count = true").replace("signal doubled = count * 2", "signal doubled = 0"), "incompatible operands for *: bool, i64"),
    ("async", "async fn App(id:i64)->i64 { var flag=true; flag *= 2; return id; }\n", "*= supports i64 accumulators only"),
    ("async", "struct Flag { active:bool }\nasync fn App(id:i64)->i64 { var flag=Flag { active:true }; flag.active *= 2; return id; }\n", "record field *= requires an i64 leaf"),
]:
    bad = OUT / (mode + "-bad.gsx")
    bad.write_text(text)
    result = compile_source(bad, mode, machine=True)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["message"] == expected and record["location"]["file"] == str(bad), record
    assert snapshot() == before
print("PASS *= rejects noninteger targets without changing prior output")
