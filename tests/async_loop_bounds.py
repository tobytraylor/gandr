#!/usr/bin/env python3
"""Native and executed-Wasm proof for async count/range loop bounds."""
from pathlib import Path
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = ROOT / "build/async-loop-bounds"
OUT.mkdir(parents=True, exist_ok=True)

bad = OUT / "bool-bound.gsx"
bad.write_text("extern async fn flag(id:i64)->bool; async fn App(id:i64)->i64 { for i in flag(id) { } return 0; }\n")
rejected = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(bad), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "async_loop_bounds_bad", "--out", str(OUT / "bool-bound-generated"),
], cwd=ROOT, text=True, capture_output=True)
assert rejected.returncode != 0 and "async for loop count requires i64" in rejected.stdout + rejected.stderr, rejected.stdout + rejected.stderr
bad_range = OUT / "bool-range-end.gsx"
bad_range.write_text("extern async fn flag(id:i64)->bool; async fn App(id:i64)->i64 { var start=0; for i in start..flag(id) { } return 0; }\n")
rejected_range = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(bad_range), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "async_loop_bounds_bad_range", "--out", str(OUT / "bool-range-end-generated"),
], cwd=ROOT, text=True, capture_output=True)
assert rejected_range.returncode != 0 and "async for range end requires i64" in rejected_range.stdout + rejected_range.stderr, rejected_range.stdout + rejected_range.stderr

generated = OUT / "generated"
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/AsyncLoopBounds.gsx"),
    "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "async_loop_bounds", "--out", str(generated),
], cwd=ROOT, check=True)

package = OUT / "async_loop_bounds"
package.mkdir(exist_ok=True)
model = package / "async_loop_bounds.goose"
shutil.copy2(generated / "async_loop_bounds.goose", model)
(package / "async_support.goose").write_text((generated / "async_support.goose").read_text())

(OUT / "conformance.goose").write_text(r'''import std;
import async_loop_bounds from "./async_loop_bounds";
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;

fn gather(m: async_loop_bounds::Program&, out: q::Work[>..]&) {
    out.clear();
    loop { let item, ok = q::take_work(m.scope); if !ok { break; } out.push(item); }
}

fn complete(m: async_loop_bounds::Program&, item: q::Work, value: i64) {
    var body: u8[>..] = [];
    format(body, value);
    assert(async_loop_bounds::complete(m, item.ticket, 200, body));
}

fn no_starts(work: q::Work[>..]&) {
    for item in work { assert(item.kind != q::START); }
}

fn main() {
    var work: q::Work[>..] = [];

    // Count bound 3, then three serial body awaits.  The loop-local index and
    // accumulator survive each suspended iteration.
    var count = async_loop_bounds::begin(0); gather(count, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 0);
    complete(count, work[0], 3); gather(count, work);
    assert(work.len == 1 && work[0].request.key == 0);
    let first = work[0]; complete(count, first, 1); gather(count, work);
    assert(work.len == 1 && work[0].request.key == 1);
    let second = work[0]; complete(count, second, 2); gather(count, work);
    assert(work.len == 1 && work[0].request.key == 2);
    complete(count, work[0], 3);
    assert(count.outcome.status == q::SUCCEEDED && count.outcome.value == 6);

    // Two range bounds are requested once, in source order, before the body.
    var ranged = async_loop_bounds::begin(1); gather(ranged, work);
    assert(work.len == 2 && work[0].request.key == 1 && work[1].request.key == 2);
    let start_work = work[0]; let end_work = work[1];
    complete(ranged, end_work, 4); gather(ranged, work);
    no_starts(work); assert(ranged.outcome.status == q::PENDING);
    complete(ranged, start_work, 1); gather(ranged, work);
    assert(work.len == 1 && work[0].request.key == 101);
    complete(ranged, work[0], 2); gather(ranged, work);
    assert(work.len == 1 && work[0].request.key == 102);
    complete(ranged, work[0], 3); gather(ranged, work);
    assert(work.len == 1 && work[0].request.key == 103);
    complete(ranged, work[0], 4);
    assert(ranged.outcome.status == q::SUCCEEDED && ranged.outcome.value == 9);

    // Zero, negative, equal and reverse bounds publish without body work.
    var zero = async_loop_bounds::begin(2); gather(zero, work);
    assert(work.len == 1 && work[0].request.key == 2); let zero_bound = work[0]; complete(zero, zero_bound, 0); gather(zero, work); no_starts(work);
    assert(zero.outcome.status == q::SUCCEEDED && zero.outcome.value == 0);
    var negative = async_loop_bounds::begin(3); gather(negative, work);
    assert(work.len == 1 && work[0].request.key == 3); let negative_bound = work[0]; complete(negative, negative_bound, -2); gather(negative, work); no_starts(work);
    assert(negative.outcome.status == q::SUCCEEDED && negative.outcome.value == 0);
    var equal = async_loop_bounds::begin(4); gather(equal, work);
    assert(work.len == 2 && work[0].request.key == 4 && work[1].request.key == 5);
    let equal_start = work[0]; let equal_end = work[1]; complete(equal, equal_start, 2); complete(equal, equal_end, 2); gather(equal, work); no_starts(work);
    assert(equal.outcome.status == q::SUCCEEDED && equal.outcome.value == 0);
    var reverse = async_loop_bounds::begin(5); gather(reverse, work);
    assert(work.len == 2 && work[0].request.key == 5 && work[1].request.key == 6);
    let reverse_start = work[0]; let reverse_end = work[1]; complete(reverse, reverse_start, 3); complete(reverse, reverse_end, 1); gather(reverse, work); no_starts(work);
    assert(reverse.outcome.status == q::SUCCEEDED && reverse.outcome.value == 0);

    // Cancellation before a bound resolves and during body iteration drains
    // the owned request; late completion is rejected.
    var before = async_loop_bounds::begin(0); gather(before, work); let before_ticket = work[0].ticket;
    async_loop_bounds::dispose(before); let cancel, has_cancel = q::take_work(before.scope);
    assert(has_cancel && cancel.kind == q::CANCEL_SCOPE && cancel.ticket.owner == before.scope.owner);
    let none_before, no_work_before = q::take_work(before.scope); assert(!no_work_before);
    var late_body: u8[>..] = []; format(late_body, 3);
    assert(!async_loop_bounds::complete(before, before_ticket, 200, late_body));
    var during = async_loop_bounds::begin(0); gather(during, work); complete(during, work[0], 1); gather(during, work);
    assert(work.len == 1 && work[0].request.key == 0); let during_ticket = work[0].ticket;
    async_loop_bounds::dispose(during); let cancel2, has_cancel2 = q::take_work(during.scope);
    assert(has_cancel2 && cancel2.kind == q::CANCEL_SCOPE && cancel2.ticket.owner == during.scope.owner);
    let none_during, no_work_during = q::take_work(during.scope); assert(!no_work_during);
    assert(!async_loop_bounds::complete(during, during_ticket, 200, late_body));

    // Both named range bounds can be canceled before either resolves.
    var both = async_loop_bounds::begin(1); gather(both, work);
    assert(work.len == 2 && work[0].request.key == 1 && work[1].request.key == 2);
    let both_start = work[0]; let both_end = work[1]; async_loop_bounds::dispose(both);
    gather(both, work); var canceled_scope = false;
    for item in work { if item.kind == q::CANCEL_SCOPE { assert(item.ticket.owner == both.scope.owner); canceled_scope = true; } else { assert(item.kind != q::START); } }
    assert(canceled_scope); let no_both, no_both_work = q::take_work(both.scope); assert(!no_both_work);
    assert(!async_loop_bounds::complete(both, both_start.ticket, 200, late_body));
    assert(!async_loop_bounds::complete(both, both_end.ticket, 200, late_body));

    // Direct call/parenthesized and member-bound range expressions.
    var direct = async_loop_bounds::begin(6); gather(direct, work);
    assert(work.len == 1 && work[0].request.key == 6);
    let direct_start = work[0]; complete(direct, direct_start, 1); gather(direct, work); assert(work.len == 1 && work[0].request.key == 7);
    let direct_end = work[0]; complete(direct, direct_end, 2); gather(direct, work);
    assert(work.len == 1 && work[0].request.key == 601); complete(direct, work[0], 2); gather(direct, work); assert(work.len == 1 && work[0].request.key == 602); complete(direct, work[0], 3); assert(direct.outcome.status == q::SUCCEEDED && direct.outcome.value == 5);
    var member = async_loop_bounds::begin(7); gather(member, work); assert(work.len == 1 && work[0].request.key == 7); complete(member, work[0], 1); gather(member, work); assert(work.len == 1 && work[0].request.key == 8); complete(member, work[0], 3); gather(member, work); assert(work.len == 1 && work[0].request.key == 701); complete(member, work[0], 2); gather(member, work); assert(work.len == 1 && work[0].request.key == 702); complete(member, work[0], 3); assert(member.outcome.status == q::SUCCEEDED && member.outcome.value == 5);
    var mutable_count = async_loop_bounds::begin(8); gather(mutable_count, work); assert(work.len == 1 && work[0].request.key == 800); complete(mutable_count, work[0], 2); gather(mutable_count, work); assert(work.len == 1 && work[0].request.key == 801); complete(mutable_count, work[0], 3); gather(mutable_count, work); assert(work.len == 1 && work[0].request.key == 802); complete(mutable_count, work[0], 4); assert(mutable_count.outcome.status == q::SUCCEEDED && mutable_count.outcome.value == 9);
    var mutable_range = async_loop_bounds::begin(9); gather(mutable_range, work); assert(work.len == 1 && work[0].request.key == 901); complete(mutable_range, work[0], 2); gather(mutable_range, work); assert(work.len == 1 && work[0].request.key == 902); complete(mutable_range, work[0], 3); assert(mutable_range.outcome.status == q::SUCCEEDED && mutable_range.outcome.value == 5);
    print("PASS async count/range bounds native/Wasm");
}
''')

native = OUT / "conformance"
wasm = OUT / "conformance.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert "PASS async count/range bounds native/Wasm" in native_output, native_output
(OUT / "native.txt").write_text(native_output)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_loop_bounds.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_LOOP_BOUNDS_OUT": str(OUT)}, check=True)
print("PASS async count/range bounds native/Wasm proof")
