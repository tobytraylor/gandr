import std;
import compiled_multi_async;
import async_tasks from "../../packages/runtime/tasks";
namespace model = compiled_multi_async; namespace q = async_tasks;
fn drain<P>(m: P&, out: q::Work[>..]&) { out.clear(); loop { let w, ok = q::take_work(m.scope); if !ok { break; } if w.kind == q::START { out.push(w); } } }
import async_tasks.async_frames;
fn main() {
    var m = model::begin(17); var work: q::Work[>..] = []; drain(m, work);
    assert(work.len == 4 && m.outcome.status == q::PENDING);
    print("PASS independent async arguments fan out before waiting for any argument to resolve");
    for i in 4 { let w = work[3 - i]; var text: u8[>..] = []; format(text, w.request.key); assert(model::complete(m, w.ticket, 200, text)); }
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 111);
    print("PASS four parameters survive nested async and synchronous helper calls with out-of-order completions");
    // Function 2 is combine; function 3 is waiting in this compiler-order fixture.
    m = model::begin_arguments(2, [1, 2, 3, 4]); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 10);
    print("PASS explicit generated multi-argument entry receives four owned scalar values");
    m = model::begin_arguments(3, [7, 2, 3, 4]); drain(m, work); assert(work.len == 1 && work[0].request.key == 7);
    assert(model::complete(m, work[0].ticket, 200, "7")); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 16);
    print("PASS additional parameters remain owned across suspension without losing their values");
    m = model::begin_arguments(2, [1, 2, 3]); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::INVALID); drain(m, work); assert(work.len == 0);
    m = model::begin_arguments(2, [1, 2, 3, 4, 5]); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::INVALID); drain(m, work); assert(work.len == 0);
    print("PASS generated entry checks reject wrong arity before dispatch");
    m = model::begin(17); drain(m, work); assert(work.len == 4); let stale = work[1].ticket;
    assert(model::complete(m, work[0].ticket, 500, "")); assert(m.outcome.status == q::FAILED && !m.scope.active);
    assert(!model::complete(m, stale, 200, "999"));
    print("PASS argument failure cancels owned siblings and prevents late nested publication");
}
