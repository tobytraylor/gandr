#!/usr/bin/env python3
"""Checked async division: one native/O2 trace and a small rejection table."""
from pathlib import Path
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_DIVISION_OUT", ROOT / "build/async-division")).resolve()
SOURCE = ROOT / "examples/async/Division.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
ENV = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))
OUT.mkdir(parents=True, exist_ok=True)
GEN = OUT / "generated"


def run(command, log):
    result = subprocess.run(list(map(str, command)), cwd=ROOT, env=ENV, text=True, capture_output=True)
    (OUT / log).write_text(result.stdout + result.stderr)
    assert result.returncode == 0, (log, result.stdout, result.stderr)
    return result.stdout


def compile_command(source, launcher=False):
    return [ROOT / ("scripts/gsxc" if launcher else "build/gsxc"), source, "--async", "--support", SUPPORT,
            "--namespace", "async_division", "--out", GEN, "--diagnostics", "json"]


run(compile_command(SOURCE, launcher=True), "compile.log")
code = (GEN / "async_division.goose").read_text()
names = re.findall(r"(?m)^async fn (\w+)\s*\(", SOURCE.read_text())
ids = {name: i + 1 for i, name in enumerate(names)}
for name in ("Quotient", "Remainder", "Skip", "Awaited"):
    assert f"if function=={ids[name]} " in code
probe = GEN / "conformance.goose"
probe.write_text('''import std;
import async_division;
import async_tasks from "__TASKS__";
namespace q=async_tasks;
namespace model=async_division;
fn check(function:i32,a:i64,b:i64,expected:i64) {
    var m=model::begin_arguments(function,[a,b]);
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==expected);
}
fn invalid(function:i32,a:i64,b:i64) {
    var m=model::begin_arguments(function,[a,b]);
    assert(m.outcome.status==q::FAILED && m.outcome.error.kind==q::INVALID);
}
fn next(m:model::Program&,key:i64) -> q::Work {
    let work,ok=q::take_work(m.scope); assert(ok && work.kind==q::START && work.request.key==key); return work;
}
fn main() {
    check(__QUOTIENT__,9,2,4); check(__QUOTIENT__,-9,2,-4); check(__QUOTIENT__,9,-2,-4);
    check(__REMAINDER__,9,4,1); check(__REMAINDER__,-9,4,3); check(__REMAINDER__,9,-4,1);
    check(__SKIP__,1,0,1); check(__SKIP__,9,2,1);
    let minimum=-9223372036854775807-1;
    invalid(__QUOTIENT__,1,0); invalid(__REMAINDER__,1,0);
    invalid(__QUOTIENT__,minimum,-1); invalid(__REMAINDER__,minimum,-1);
    var good=model::begin_arguments(__AWAITED__,[41,2]);
    let first=next(good,41); let held=next(good,42);
    assert(model::complete(good,first.ticket,200,"10"));
    assert(good.outcome.status==q::PENDING);
    assert(model::complete(good,held.ticket,200,"10"));
    assert(good.outcome.status==q::SUCCEEDED && good.outcome.value==5);
    var bad=model::begin_arguments(__AWAITED__,[41,0]);
    let bad_first=next(bad,41); let bad_held=next(bad,42);
    assert(model::complete(bad,bad_first.ticket,200,"10"));
    assert(bad.outcome.status==q::FAILED && bad.outcome.error.kind==q::INVALID);
    assert(!model::complete(bad,bad_held.ticket,200,"10"));
    print("PASS checked signed division/remainder, lazy zero and held-task cancellation");
}
'''.replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
    .replace("__QUOTIENT__", str(ids["Quotient"]))
    .replace("__REMAINDER__", str(ids["Remainder"]))
    .replace("__SKIP__", str(ids["Skip"]))
    .replace("__AWAITED__", str(ids["Awaited"])))
run([ROOT / "scripts/goose", "build", "--debug", "-o", OUT / "conformance", probe], "native-build.log")
run([OUT / "conformance"], "native.txt")
run([TOOL / "bin/goosew", probe, "--stdlib", TOOL / "stdlib-web", "-O2", "-o", OUT / "conformance.wasm"], "wasm-build.log")
run(["node", ROOT / "tests/wasm_stdout_parity.mjs", OUT / "conformance.wasm", OUT / "native.txt"], "wasm-run.log")

before = {str(p.relative_to(GEN)): p.read_bytes() for p in GEN.rglob("*") if p.is_file()}
for name, text, message, token in [
    ("zero", "async fn App(id:i64)->i64 { return id / 0; }", "division or remainder by literal zero is not supported", "0"),
    ("negative-zero", "async fn App(id:i64)->i64 { return id % -0; }", "division or remainder by literal zero is not supported", "-0"),
    ("sync", "fn Bad(a:i64,b:i64)->i64 { return a / b; } async fn App(id:i64)->i64 { return Bad(id,2); }", "division/remainder are outside the first async profile", "a /"),
]:
    path = OUT / f"{name}.gsx"
    path.write_text(text + "\n")
    result = subprocess.run(list(map(str, compile_command(path))), cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    assert diagnostic["message"] == message, diagnostic
    location = diagnostic["location"]
    assert location["file"] == str(path) and location["line"] == 1, diagnostic
    assert location["column"] == text.index(token) + 1, diagnostic
    assert {str(p.relative_to(GEN)): p.read_bytes() for p in GEN.rglob("*") if p.is_file()} == before
print("PASS async division/remainder native/O2 and located output-preserving guards")
