#!/usr/bin/env python3
"""B004 local type annotations check names without changing generated behavior."""
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-typed-locals"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async_records/TypedLocals.gsx"
GEN = OUT / "generated"
SUPPORT = ROOT / "examples/async/capabilities.goose"
NAMESPACE = "async_typed_locals"
ENV = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))


def compile_source(source, output, launcher=False):
    return subprocess.run([str(ROOT / ("scripts/gsxc" if launcher else "build/gsxc")), str(source),
                           "--async", "--support", str(SUPPORT), "--namespace", NAMESPACE,
                           "--out", str(output), "--diagnostics", "json"],
                          cwd=ROOT, env=ENV, text=True, capture_output=True, timeout=90)


result = compile_source(SOURCE, GEN, launcher=True)
assert result.returncode == 0, result.stdout + result.stderr
inferred = OUT / "Inferred.gsx"
inferred.write_text(re.sub(r"\b(let|var)(\s+\w+)\s*:\s*\w+\s*=", r"\1\2 =", SOURCE.read_text()))
result = compile_source(inferred, OUT / "inferred")
assert result.returncode == 0, result.stdout + result.stderr
assert (GEN / f"{NAMESPACE}.goose").read_bytes() == (OUT / f"inferred/{NAMESPACE}.goose").read_bytes(), "annotations changed generated code"
# Optional trailing commas preserve the same typed AST and generated model.
trailing = OUT / "Trailing.gsx"
trailing_text = SOURCE.read_text()
for old in ("value: i64)", "id: i64)", "fetchNumber(id)", "fetchNumber(id + 1)", "loadProfile(id)", "doubled(count)"):
    assert old in trailing_text
    trailing_text = trailing_text.replace(old, old[:-1] + ",)")
trailing.write_text(trailing_text)
result = compile_source(trailing, OUT / "trailing")
assert result.returncode == 0, result.stdout + result.stderr
assert (GEN / f"{NAMESPACE}.goose").read_bytes() == (OUT / f"trailing/{NAMESPACE}.goose").read_bytes(), "trailing commas changed generated code"
commented = OUT / "Comments.gsx"
commented.write_text(SOURCE.read_text().replace("var count: i64", "var /* π 🪿 outer /* inner */ end */ count: i64", 1))
result = compile_source(commented, OUT / "comments")
assert result.returncode == 0, result.stdout + result.stderr
assert (GEN / f"{NAMESPACE}.goose").read_bytes() == (OUT / f"comments/{NAMESPACE}.goose").read_bytes(), "comments changed generated code"
model = OUT / "model"
model.mkdir(exist_ok=True)
for name in (f"{NAMESPACE}.goose", "async_support.goose"):
    shutil.copy2(GEN / name, model / name)
fixture = OUT / "conformance.goose"
fixture.write_text('''import std;
import async_typed_locals from "./model";
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn next(m:async_typed_locals::Program&, key:i64) -> q::Work {
    let work,ok=q::take_work(m.scope); assert(ok && work.kind==q::START && work.request.key==key); return work;
}
fn finish(m:async_typed_locals::Program&, work:q::Work, value:i64) {
    var bytes:u8[>..]=[]; format(bytes,value); assert(async_typed_locals::complete(m,work.ticket,200,bytes));
}
fn check(first:i64, second:i64, expected:i64) {
    var m=async_typed_locals::begin(2); finish(m,next(m,2),first);
    assert(m.outcome.status==q::PENDING); finish(m,next(m,3),second);
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==expected);
    print("TYPED ",first,",",second," -> ",expected);
}
fn main() {
    check(3,4,1029); check(-2,1,8);
    var m=async_typed_locals::begin(2); let held=next(m,2); async_typed_locals::dispose(m);
    assert(m.outcome.status==q::CANCELLED && !async_typed_locals::complete(m,held.ticket,200,"100"));
    print("PASS annotated scalar/text/enum/record locals and cancellation");
}
''')
native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
result = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
(OUT / "native.txt").write_text(result.stdout)
(OUT / "native.stderr").write_text(result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
assert result.stdout.splitlines() == ["TYPED 3,4 -> 1029", "TYPED -2,1 -> 8",
                                      "PASS annotated scalar/text/enum/record locals and cancellation"]
wasm = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(wasm / "bin/goosew"), str(fixture), "--stdlib", str(wasm / "stdlib-web"),
                "-O2", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/wasm_stdout_parity.mjs"), str(OUT / "conformance.wasm"), str(OUT / "native.txt")], cwd=ROOT, check=True)

before = {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
          for p in GEN.rglob("*") if p.is_file()}
reports = {}
for name, old, new, expected in [
    ("integer", "var count: i64", "var count: bool", "count expects bool, received i64"),
    ("string", "var label: string", "var label: i64", "label expects i64, received string"),
    ("boolean", "let enabled: bool", "let enabled: i64", "enabled expects i64, received bool"),
    ("enum", "let mode: Mode", "let mode: OtherMode", "mode expects OtherMode, received Mode"),
    ("record", "let old: Profile", "let old: OtherProfile", "old expects OtherProfile, received Profile"),
    ("helper", "let factor: i64", "let factor: bool", "factor expects bool, received i64"),
    ("await", "var profile: Profile = await", "var profile: Profile =", "mutable local async initializers require await"),
]:
    original = SOURCE.read_text()
    assert old in original
    bad = OUT / f"{name}.gsx"
    bad.write_bytes(original.replace(old, new).replace("\n", "\r\n").encode())
    rejected = compile_source(bad, GEN)
    assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
    record = json.loads(rejected.stdout)
    assert expected in record["message"], record
    assert record["location"]["file"] == str(bad), record
    assert record["excerpt"] and record["location"]["columnUnit"] == "unicode-codepoint", record
    assert {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GEN.rglob("*") if p.is_file()} == before
    reports[name] = record
(OUT / "diagnostics.json").write_text(json.dumps(reports, indent=2) + "\n")
print("PASS async local annotations, identical inferred code, native/O2 execution and type guards")
