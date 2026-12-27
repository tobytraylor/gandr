#!/usr/bin/env python3
"""B004 else-if branch selection and suspension, native and O2 Wasm."""
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-else-if"
OUT.mkdir(parents=True, exist_ok=True)
GEN = OUT / "generated"
source = ROOT / "examples/async/ElseIf.gsx"
command = [str(ROOT / "scripts/gsxc"), str(source), "--async", "--support",
           str(ROOT / "examples/async/capabilities.goose"), "--namespace", "async_else_if", "--out", str(GEN)]
subprocess.run(command, cwd=ROOT, check=True)
package = OUT / "model"
package.mkdir(exist_ok=True)
for name in ("async_else_if.goose", "async_support.goose"):
    shutil.copy2(GEN / name, package / name)
fixture = OUT / "conformance.goose"
fixture.write_text('''import std;
import async_else_if from "./model";
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;

fn next(m: async_else_if::Program&, key:i64) -> q::Work {
    let work, ok = q::take_work(m.scope);
    assert(ok && work.kind == q::START && work.request.key == key);
    return work;
}
fn finish(m: async_else_if::Program&, work:q::Work, value:i64) {
    var bytes:u8[>..]=[]; format(bytes,value);
    assert(async_else_if::complete(m,work.ticket,200,bytes));
}
fn no_starts(m: async_else_if::Program&) {
    loop { let work,ok=q::take_work(m.scope); if !ok { break; } assert(work.kind != q::START); }
}
fn check(value:i64, branch_key:i64, extra:i64, expected:i64) {
    var m=async_else_if::begin(42); assert(m.outcome.status==q::PENDING);
    finish(m,next(m,42),value);
    if branch_key>=0 {
        assert(m.outcome.status==q::PENDING);
        let work=next(m,branch_key); no_starts(m);
        finish(m,work,extra);
    }
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==expected);
    no_starts(m); print("BRANCH ",value," -> ",expected);
}
fn main() {
    check(-5,-1,0,11); check(0,100,7,27); check(5,200,8,38); check(20,300,9,49);
    var canceled=async_else_if::begin(42); finish(canceled,next(canceled,42),5);
    let held=next(canceled,200); async_else_if::dispose(canceled);
    assert(canceled.outcome.status==q::CANCELLED);
    assert(!async_else_if::complete(canceled,held.ticket,200,"999")); no_starts(canceled);
    var failed=async_else_if::begin(42); finish(failed,next(failed,42),0);
    let work=next(failed,100); assert(async_else_if::complete(failed,work.ticket,503,"unavailable"));
    assert(failed.outcome.status==q::FAILED); no_starts(failed);
    print("PASS else-if selected awaits, cancellation and failure");
}
''')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
result = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
(OUT / "native.txt").write_text(result.stdout)
(OUT / "native.stderr").write_text(result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
assert result.stdout.splitlines() == ["BRANCH -5 -> 11", "BRANCH 0 -> 27", "BRANCH 5 -> 38", "BRANCH 20 -> 49",
                                      "PASS else-if selected awaits, cancellation and failure"]
wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(wasm_tool / "bin/goosew"), str(fixture), "--stdlib", str(wasm_tool / "stdlib-web"),
                "-O2", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/wasm_stdout_parity.mjs"), str(OUT / "conformance.wasm"),
                str(OUT / "native.txt")], cwd=ROOT, check=True)

before = {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
          for p in GEN.rglob("*") if p.is_file()}
for name, text, message in [
    ("wrong-condition", source.read_text().replace("else if value == 0 { result", "else if 1 { result"), "async if condition requires bool"),
    ("deep-chain", "async fn App(id:i64)->i64 { if id<0 { return 0; }" +
     " else if id<1 { return 1; }" * 18 + " else { return 2; } }", "async block nesting exceeds 16"),
]:
    bad = OUT / f"{name}.gsx"
    bad.write_text(text)
    # Use the prepared compiler; these are parser/lowering checks, not rebuilds.
    rejected = subprocess.run([str(ROOT / "build/gsxc"), str(bad), *command[2:], "--diagnostics", "json"],
                              cwd=ROOT, text=True, capture_output=True,
                              env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT)))
    assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
    diagnostic = json.loads(rejected.stdout)
    assert message in diagnostic["message"] and diagnostic["location"]["file"] == str(bad), diagnostic
    assert {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GEN.rglob("*") if p.is_file()} == before
print("PASS async else-if native/O2 Wasm parity and bounded rejection")
