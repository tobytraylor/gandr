#!/usr/bin/env python3
"""Focused native/Wasm proof for an explicitly awaited mutable initializer."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = Path(tempfile.mkdtemp(prefix="async-var-initializer-", dir=ROOT / "build"))
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/VarInitializer.gsx"), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "var_initializer", "--out", str(OUT / "generated")], cwd=ROOT, check=True)
model = OUT / "var_initializer.goose"
shutil.copy2(OUT / "generated/var_initializer.goose", model)
model.write_text(model.read_text().replace(str(ROOT / "packages/runtime/tasks"), "../../packages/runtime/tasks"))
shutil.copy2(ROOT / "examples/async/capabilities.goose", OUT / "async_support.goose")
(OUT / "conformance.goose").write_text('''import std;
import var_initializer;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn gather(m: var_initializer::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn main() { var m = var_initializer::begin_function(1, 3); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 1 && work[0].request.key == 3); var body: u8[>..] = []; format(body, 30); assert(var_initializer::complete(m, work[0].ticket, 200, body)); gather(m, work); assert(work.len == 1 && work[0].request.key == 4); body.clear(); format(body, 40); assert(var_initializer::complete(m, work[0].ticket, 200, body)); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 100); print("PASS awaited var initializer, immutable snapshot and += mutation"); }
''')
native = OUT / "native"
wasm = OUT / "conformance.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert "PASS awaited var initializer" in native_output
(OUT / "native.txt").write_text(native_output)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_var_initializer.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_VAR_INITIALIZER_OUT": str(OUT)}, check=True)
print("PASS async var initializer native/Wasm proof")
