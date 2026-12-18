import std;
import compiled_async;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
namespace q = async_tasks; namespace model = compiled_async;
fn gather<P>(m: P&, out: q::Work[>..]&) {
    out.clear(); loop { let work, ok = q::take_work(m.scope); if !ok { break; } if work.kind == q::START { out.push(work); } }
}
fn answer<P>(m: P&, task: q::Work, number: i64) {
    var text: u8[>..] = []; format(text, number); assert(model::complete(m, task.ticket, 200, text));
}
fn main() {
    var work: q::Work[>..] = [];
    var dependent = model::begin(0); gather(dependent, work); assert(work.len == 2 && work[0].request.key == 10 && work[1].request.key == 12);
    let first = work[0]; let independent = work[1]; answer(dependent, independent, 12); gather(dependent, work); assert(work.len == 0);
    answer(dependent, first, 10); gather(dependent, work); assert(work.len == 1 && work[0].request.key == 11); answer(dependent, work[0], 11);
    assert(dependent.outcome.status == q::SUCCEEDED && dependent.outcome.value == 23);
    print("PASS dependent calls wait for arguments without blocking independent declarations");
    var sequence = model::begin(1); gather(sequence, work); assert(work.len == 1 && work[0].request.key == 20);
    answer(sequence, work[0], 20); gather(sequence, work); assert(work.len == 1 && work[0].request.key == 21); answer(sequence, work[0], 21);
    assert(sequence.outcome.status == q::SUCCEEDED && sequence.outcome.value == 41);
    print("PASS explicit await sequences later work and synchronous helpers/print receive ready values");
    var joined = model::begin(2); gather(joined, work); assert(work.len == 2);
    let ignored = work[0]; answer(joined, work[1], 31); assert(joined.outcome.status == q::PENDING);
    answer(joined, ignored, 30); assert(joined.outcome.status == q::SUCCEEDED && joined.outcome.value == 31);
    print("PASS function completion joins unconsumed owned operations");
    var failed = model::begin(2); gather(failed, work); answer(failed, work[1], 31);
    assert(model::complete(failed, work[0].ticket, 500, "")); assert(failed.outcome.status == q::FAILED);
    print("PASS an unconsumed owned failure cannot be hidden by a ready return value");
    var selected = model::begin(3); gather(selected, work); assert(work.len == 1 && work[0].request.key == 99);
    answer(selected, work[0], 99); assert(selected.outcome.value == 99);
    print("PASS short-circuit and conditional expressions never start unselected calls");
    var barrier = model::begin(4); gather(barrier, work); assert(work.len == 1 && work[0].request.key == 40);
    answer(barrier, work[0], 1); gather(barrier, work); assert(work.len == 1 && work[0].request.key == 50);
    answer(barrier, work[0], 50); gather(barrier, work); assert(work.len == 1 && work[0].request.key == 70);
    answer(barrier, work[0], 70); assert(barrier.outcome.value == 70);
    print("PASS unresolved if and explicit branch await preserve reachability barriers");
    var alternate = model::begin(4); gather(alternate, work); answer(alternate, work[0], 0);
    gather(alternate, work); assert(work.len == 1 && work[0].request.key == 60);
    answer(alternate, work[0], 60); gather(alternate, work); assert(work.len == 1 && work[0].request.key == 70);
    answer(alternate, work[0], 70); assert(alternate.outcome.status == q::SUCCEEDED);
    print("PASS selected else work progresses without executing the true branch");
}
