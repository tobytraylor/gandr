#!/usr/bin/env python3
"""B004 saved integer-count async-loop native/Wasm proof."""
from pathlib import Path
import os
import tempfile
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = Path(tempfile.mkdtemp(prefix="async-saved-loop-", dir=ROOT / "build"))
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/SavedLoop.gsx"),
    "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "saved_loop", "--out", str(OUT / "generated")
], cwd=ROOT, check=True)
shadowed = OUT / "reject_shadow.gsx"
shadowed.write_text("extern async fn fetchNumber(id: i64) -> i64; async fn Bad(id: i64) -> i64 { let i = id; for i in 1 { let value = fetchNumber(i); } return i; }\n")
shadow = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(shadowed), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "reject_shadow", "--out", str(OUT / "shadow-generated")
], cwd=ROOT, capture_output=True, text=True)
assert shadow.returncode != 0 and "duplicate async local or parameter" in (shadow.stdout + shadow.stderr)
outside = OUT / "reject_break.gsx"
outside.write_text("async fn Bad(id: i64) -> i64 { break; return id; }\n")
outside_result = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(outside), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "reject_break", "--out", str(OUT / "break-generated")
], cwd=ROOT, capture_output=True, text=True)
assert outside_result.returncode != 0 and "break is only valid inside an async for loop" in (outside_result.stdout + outside_result.stderr)
post_loop = OUT / "reject_loop_name.gsx"
post_loop.write_text("async fn Bad(id: i64) -> i64 { for i in 1 { let value = id; } return i; }\n")
post_loop_result = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(post_loop), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "reject_loop_name", "--out", str(OUT / "loop-name-generated")
], cwd=ROOT, capture_output=True, text=True)
assert post_loop_result.returncode != 0
bad_mutable = OUT / "reject_mutable_initializer.gsx"
bad_mutable.write_text("extern async fn fetchNumber(id: i64) -> i64; async fn Bad(id: i64) -> i64 { var total = fetchNumber(id); total += 1; return total; }\n")
bad_mutable_result = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(bad_mutable), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "reject_mutable_initializer", "--out", str(OUT / "mutable-initializer-generated")
], cwd=ROOT, capture_output=True, text=True)
assert bad_mutable_result.returncode != 0 and "mutable local async initializers require await" in (bad_mutable_result.stdout + bad_mutable_result.stderr)
bad_read = OUT / "reject_mutable_read.gsx"
bad_read.write_text("extern async fn fetchNumber(id: i64) -> i64; async fn Bad(id: i64) -> i64 { var total = 0; let pending = fetchNumber(id); let sum = pending + total; total += 1; return sum; }\n")
bad_read_result = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(bad_read), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "reject_mutable_read", "--out", str(OUT / "mutable-read-generated")
], cwd=ROOT, capture_output=True, text=True)
assert bad_read_result.returncode != 0 and "unawaited async expressions cannot read mutable locals" in (bad_read_result.stdout + bad_read_result.stderr)
model = OUT / "saved_loop.goose"
shutil.copy2(OUT / "generated/saved_loop.goose", model)
text = model.read_text()
text = text.replace(str(ROOT / "packages/runtime/tasks"), "../../packages/runtime/tasks")
model.write_text(text)
shutil.copy2(ROOT / "examples/async/capabilities.goose", OUT / "async_support.goose")
(OUT / "conformance.goose").write_text('''import std;
import saved_loop;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn gather(m: saved_loop::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn main() { var count = saved_loop::begin_function(7,70); var count_work: q::Work[>..] = []; var count_body: u8[>..] = []; for iteration in 70 { gather(count,count_work); assert(count_work.len==1 && count_work[0].request.key==70+iteration); count_body.clear(); format(count_body,70+iteration); assert(saved_loop::complete(count,count_work[0].ticket,200,count_body)); } assert(count.outcome.status==q::SUCCEEDED && count.outcome.value==70); var zero_count=saved_loop::begin_function(7,0); gather(zero_count,count_work); assert(zero_count.outcome.status==q::SUCCEEDED && count_work.len==0); var empty = saved_loop::begin_function(3,0); var empty_work: q::Work[>..] = []; gather(empty, empty_work); assert(empty_work.len == 0 && empty.outcome.status == q::SUCCEEDED && empty.outcome.value == 0); var reverse = saved_loop::begin_function(4,0); gather(reverse, empty_work); assert(reverse.outcome.status == q::SUCCEEDED && reverse.outcome.value == 0 && empty_work.len == 0); var ranged = saved_loop::begin_function(2,10); var range_work: q::Work[>..] = []; var range_body: u8[>..] = []; var range_expected:i64 = 8; for iteration in 5 { gather(ranged, range_work); assert(range_work.len == 1 && range_work[0].request.key == range_expected); range_body.clear(); format(range_body, range_expected); assert(saved_loop::complete(ranged, range_work[0].ticket, 200, range_body)); range_expected += 1; } assert(ranged.outcome.status == q::SUCCEEDED && ranged.outcome.value == 10); var unused = saved_loop::begin_function(5,10); var unused_work: q::Work[>..] = []; var unused_expected:i64 = 8; for iteration in 5 { gather(unused, unused_work); assert(unused_work.len == 1 && unused_work[0].request.key == unused_expected); range_body.clear(); format(range_body, unused_expected); assert(saved_loop::complete(unused, unused_work[0].ticket, 200, range_body)); unused_expected += 1; } assert(unused.outcome.status == q::SUCCEEDED && unused.outcome.value == 10); var cancelled = saved_loop::begin_function(6,70); var cancelled_work: q::Work[>..] = []; gather(cancelled, cancelled_work); assert(cancelled_work.len == 1); let cancelled_ticket = cancelled_work[0].ticket; saved_loop::dispose(cancelled); assert(!saved_loop::complete(cancelled, cancelled_ticket, 200, [])); var retry = saved_loop::begin_function(6,0); gather(retry, empty_work); assert(retry.outcome.status == q::SUCCEEDED && retry.outcome.value == 0 && empty_work.len == 0); var m = saved_loop::begin_function(6,70); var work: q::Work[>..] = []; var body: u8[>..] = []; var expected:i64 = 71; for iteration in 19 { gather(m, work); assert(work.len == 1 && work[0].request.key == expected); body.clear(); format(body, expected); assert(saved_loop::complete(m, work[0].ticket, 200, body)); expected += 1; } assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 70); var sum = saved_loop::begin_function(9,3); var sum_work: q::Work[>..] = []; for iteration in 3 { gather(sum, sum_work); assert(sum_work.len == 1 && sum_work[0].request.key == 3 + iteration); var sum_body: u8[>..] = []; format(sum_body, 10 + iteration * 10); assert(saved_loop::complete(sum, sum_work[0].ticket, 200, sum_body)); } assert(sum.outcome.status == q::SUCCEEDED && sum.outcome.value == 60); var snapshot = saved_loop::begin_function(10,3); var snapshot_work: q::Work[>..] = []; gather(snapshot, snapshot_work); assert(snapshot_work.len == 1 && snapshot_work[0].request.key == 3); var snapshot_body: u8[>..] = []; format(snapshot_body, 10); assert(saved_loop::complete(snapshot, snapshot_work[0].ticket, 200, snapshot_body)); assert(snapshot.outcome.status == q::SUCCEEDED && snapshot.outcome.value == 21); print("PASS saved async integer-count and half-open range loops retain continuation across break/continue, drain unused tasks, preserve immutable snapshots, accumulate across suspension and survive cancellation/retry"); }
''')
native = OUT / "conformance"
wasm = OUT / "conformance.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert "PASS saved async integer-count" in native_output
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
(OUT / "native.txt").write_text(native_output)
subprocess.run(["node", str(ROOT / "tests/async_saved_loop.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_SAVED_LOOP_OUT": str(OUT)}, check=True)
nested_conformance = OUT / "nested_conformance.goose"
nested_conformance.write_text('''import std;
import saved_loop;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn gather(m: saved_loop::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn main() { var m=saved_loop::begin_function(8,10); var work:q::Work[>..]=[]; var expected:i64[2]=[11,21]; for outer in 2 { gather(m,work); assert(work.len==1 && work[0].request.key==expected[outer]); var body:u8[>..]=[]; format(body,expected[outer]); assert(saved_loop::complete(m,work[0].ticket,200,body)); } assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==10); print("PASS nested saved async loops isolate inner break/continue"); }
''')
nested_native = OUT / "nested_conformance"
nested_wasm = OUT / "nested_conformance.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(nested_native), str(nested_conformance)], cwd=ROOT, check=True)
nested_output = subprocess.check_output([str(nested_native)], cwd=ROOT, text=True)
assert "PASS nested saved async loops" in nested_output
(OUT / "nested_native.txt").write_text(nested_output)
subprocess.run([str(TOOL / "bin/goosew"), str(nested_conformance), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(nested_wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_nested_loop.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_NESTED_LOOP_OUT": str(OUT)}, check=True)
cpu = OUT / "cpu"
cpu.mkdir()
(cpu / "CpuLoop.gsx").write_text("async fn App(id: i64) -> i64 { for i in 5000 { let value = i; } return id; }\n")
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(cpu / "CpuLoop.gsx"), "--async",
    "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "cpu_loop", "--out", str(cpu / "generated")
], cwd=ROOT, check=True)
cpu_model = cpu / "cpu_loop.goose"
shutil.copy2(cpu / "generated/cpu_loop.goose", cpu_model)
cpu_text = cpu_model.read_text().replace(str(ROOT / "packages/runtime/tasks"), "../../../packages/runtime/tasks")
cpu_model.write_text(cpu_text)
(cpu / "conformance.goose").write_text('''import std;
import cpu_loop;
namespace q = async_tasks;
fn main() { var m = cpu_loop::begin(7); var turns:i64=0; loop { let w,ok=q::take_work(m.scope); if !ok { break; } if w.kind==q::CONTINUE { turns+=1; cpu_loop::continue_work(m); } } assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 7 && turns > 0); print("PASS CPU-only loop yields and completes beyond the scheduler quantum"); }
'''.replace("namespace q = async_tasks;", "import async_tasks from \"../../../packages/runtime/tasks\";\nnamespace q = async_tasks;"))
cpu_native = cpu / "conformance"
cpu_wasm = cpu / "conformance.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(cpu_native), str(cpu / "conformance.goose")], cwd=ROOT, check=True)
cpu_output = subprocess.check_output([str(cpu_native)], cwd=ROOT, text=True)
assert "PASS CPU-only loop yields and completes beyond the scheduler quantum" in cpu_output
(cpu / "native.txt").write_text(cpu_output)
subprocess.run([str(TOOL / "bin/goosew"), str(cpu / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(cpu_wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_cpu_loop.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_CPU_LOOP_OUT": str(cpu)}, check=True)
subprocess.run(["node", str(ROOT / "tests/async_saved_loop_js.mjs")], cwd=ROOT, check=True)
print("B004 saved async loop native/Wasm/JavaScript proof passed")
