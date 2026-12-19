#!/usr/bin/env python3
"""Probe independent prerequisites of async calls and flat-record construction."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
BASE = ROOT / "build" / "async-argument-readiness"

CASES = {
    "helper": '''extern async fn fetchNumber(id:i64)->i64;
fn combine(a:i64,b:i64)->i64{return a+b;}
async fn loadPair(id:i64)->i64{let first=fetchNumber(id);let second=fetchNumber(id+1);return combine(first,second);}
async fn App(id:i64)->i64{return loadPair(id);}''',
    "record": '''struct Pair{first:i64,second:i64}
extern async fn fetchNumber(id:i64)->i64;
async fn loadPair(id:i64)->Pair{let first=fetchNumber(id);let second=fetchNumber(id+1);return Pair{first:first,second:second};}
async fn App(id:i64)->Pair{return loadPair(id);}''',
}

for name, text in CASES.items():
    out = BASE / name; generated = out / "generated"; compile = out / "compile"
    generated.mkdir(parents=True, exist_ok=True); (compile / "model").mkdir(parents=True, exist_ok=True); (compile / "support").mkdir(parents=True, exist_ok=True)
    source = out / "source.gsx"; source.write_text(text)
    subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "readiness_model", "--out", str(generated)], cwd=ROOT, check=True)
    model = (generated / "readiness_model.goose").read_text().replace("import async_support;", 'import async_support from "../support";')
    (compile / "model/readiness_model.goose").write_text(model)
    (compile / "support/async_support.goose").write_text((ROOT / "examples/async/capabilities.goose").read_text())
    fixture = out / "fixture.goose"
    fixture.write_text('''import std;
import readiness_model from "./compile/model";
import async_tasks from "../../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_support from "./compile/support";
namespace q=async_tasks; namespace f=async_frames;
fn main(){var m=readiness_model::begin(10);var count:i64=0;var trace:u8[>..]=[];loop{let w,ok=q::take_work(m.scope);if !ok{break;}if w.kind==q::START{count++;format(trace,w.request.key,",");}}assert(count==2);assert(trace=="10,11,");readiness_model::dispose(m);print(count);}
''')
    native = out / "fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
    assert subprocess.check_output([str(native)], cwd=ROOT, text=True).strip() == "2"
    subprocess.run([str(TOOL / "bin/goosew"), str(fixture), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "-o", str(out / "fixture.wasm")], cwd=ROOT, check=True)
print("PASS async call arguments and flat-record members dispatch both independent requests before completion")
