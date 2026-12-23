#!/usr/bin/env python3
"""Focused B002 proof for the shared native/Wasm scheduler observation boundary."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

SOURCE = f'''import std;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace q = async_tasks;
namespace sched = async_tasks;
var checks: i32 = 0;
fn check(value: bool, message: const u8[:]) {{ assert(value); checks++; print(message); }}
fn main() {{
    var s = q::scope();
    var pool = q::store(s, 0 as i64);
    let task = q::start(s, pool, q::request(1, "work"), 10);
    let initial = sched::observe(s);
    check(initial.state == sched::WORK_READY && initial.work == 1, "PASS scheduler observes queued work");
    let work, ok = q::take_work(s);
    check(ok && work.kind == q::START, "PASS scheduler exposes canonical work item");
    let waiting = sched::observe(s);
    check(waiting.state == sched::DEADLINE_READY && waiting.deadline == 10, "PASS scheduler retains exact deadline after dispatch");
    let before = q::advance(s, 9); let before_wake = sched::observe(s);
    check(before && before_wake.state == sched::DEADLINE_READY && q::read(s, pool, task).status == q::PENDING, "PASS scheduler does not fire before deadline");
    let due_ok = q::advance(s, 10); let due = sched::observe(s);
    check(due_ok && due.state == sched::WORK_READY && q::read(s, pool, task).status == q::TIMED_OUT, "PASS scheduler advances exactly at deadline");
    let cleanup, cleanup_ok = q::take_work(s);
    check(cleanup_ok && cleanup.kind == q::CANCEL, "PASS scheduler exposes timeout cancellation to the host");
    q::dispose(s); let closed = sched::observe(s);
    check(closed.state == sched::CANCEL_READY && !s.active && closed.work == 1, "PASS scheduler exposes queued scope cancellation");
    let cancelled, cancelled_ok = q::take_work(s);
    check(cancelled_ok && cancelled.kind == q::CANCEL_SCOPE, "PASS scheduler exposes scope cancellation to the host");
    let drained = sched::observe(s);
    check(drained.state == sched::CLOSED && drained.work == 0, "PASS scheduler closes after cancellation drain");
    print("CHECKS", checks);
}}
'''

out = ROOT / "build/b002-scheduler"
out.mkdir(parents=True, exist_ok=True)
source = out / "scheduler.goose"
source.write_text(SOURCE)
native = out / "native"
wasm = out / "scheduler.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(source)], cwd=ROOT, check=True)
native_out = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert "CHECKS9" in native_out, native_out
subprocess.run([str(TOOL / "bin/goosew"), str(source), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
assert wasm.read_bytes()[:4] == b"\0asm"
(out / "native.txt").write_text(native_out)
subprocess.run(["node", str(ROOT / "tests/scheduler_adapter.mjs"), str(wasm), str(out / "native.txt")], cwd=ROOT, check=True)
print("B002 scheduler adapter native/Wasm checks passed")
