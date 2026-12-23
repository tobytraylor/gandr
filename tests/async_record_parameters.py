#!/usr/bin/env python3
"""Standalone async flat-record parameter execution on native and Wasm."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-record-parameters"
SOURCE = ROOT / "examples/async_records/RecordArguments.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(SOURCE), "--async", "--support", str(SUPPORT),
    "--namespace", "record_parameter_model", "--out", str(OUT),
], cwd=ROOT, check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert manifest["profile"] == "scalar-async"

(OUT / "fixture.goose").write_text('''import std;
import os;
import record_parameter_model;
import async_tasks from "../../packages/runtime/tasks";
namespace q=async_tasks;
fn main() {
    var model=record_parameter_model::begin_function(2,7);
    var work:q::Work[>..]=[]; var body:u8[>..]=[];
    loop { let item,ok=q::take_work(model.scope); if !ok { break; }
        if item.kind==q::START { work.push(item); }
    }
    assert(work.len==1 && work[0].request.key==8);
    format(body,work[0].request.key);
    assert(record_parameter_model::complete(model,work[0].ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED);
    var rendered:u8[>..]=[]; record_parameter_model::render(rendered,model);
    assert(rendered=="{\\"status\\":2,\\"error\\":0,\\"value\\":\\"π 🪿\\"}");
    var canceled=record_parameter_model::begin_function(2,7);
    work.clear();
    loop { let item,ok=q::take_work(canceled.scope); if !ok { break; }
        if item.kind==q::START { work.push(item); }
    }
    assert(work.len==1); let late=work[0].ticket;
    record_parameter_model::dispose(canceled);
    assert(!record_parameter_model::complete(canceled,late,200,body));
    print("PASS async record parameter native");
}
''')
native = OUT / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
assert run.returncode == 0, run.stdout + run.stderr
assert "PASS async record parameter native" in run.stdout

wasm_source = OUT / "wasm_fixture.goose"
wasm_source.write_text((OUT / "fixture.goose").read_text().replace(
    'print("PASS async record parameter native")',
    'print("PASS async record parameter Wasm")'))
subprocess.run([
    str(TOOL / "bin/goosew"), str(wasm_source), "--stdlib", str(TOOL / "stdlib-web"),
    "-O2", "-o", str(OUT / "probe.wasm"),
], cwd=ROOT, check=True)
env = dict(os.environ, GANDR_ASYNC_RECORD_PARAMETERS_OUT=str(OUT))
subprocess.run(["node", str(ROOT / "tests/async_record_parameters.mjs")], cwd=ROOT, env=env, check=True)

def rejected(name, source, fragment):
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    entry = folder / "Bad.gsx"
    entry.write_text(source)
    result = subprocess.run([
        str(ROOT / "scripts/gsxc"), str(entry), "--async", "--support", str(SUPPORT),
        "--namespace", "record_parameter_negative", "--out", str(folder / "out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0, result.stderr
    assert fragment in result.stderr, result.stderr

rejected(
    "nominal-mismatch",
    'struct Request { id:i64, name:string, active:bool } struct Other { id:i64, name:string, active:bool }\n'
    'async fn read(request:Request)->i64 { return request.id; }\n'
    'async fn App(id:i64)->i64 { let value=Other { id:id, name:"x", active:false }; return read(value); }\n',
    "argument type does not match",
)
rejected(
    "text-capacity",
    'struct Request { id:i64, name:string, active:bool }\n'
    'async fn read(request:Request)->string { return request.name; }\n'
    'async fn App(id:i64)->string { let value=Request { id:id, name:"' + ('x' * 257) + '", active:false }; return read(value); }\n',
    "async string literal exceeds 256 UTF-8 bytes",
)
(OUT / "report.json").write_text(json.dumps({
    "profile": manifest["profile"],
    "native": True,
    "wasmExecuted": True,
    "recordParameter": "Request { id:i64, name:string, active:bool }",
    "awaitedDependency": "fetchNumber(request.id)",
    "cancellation": "late completion rejected after owner disposal",
    "negativeChecks": ["nominal record identity", "256-byte owned text bound"],
    "fullSuiteRun": False,
}, indent=2) + "\n")
print("PASS async flat-record parameter native/Wasm execution")
