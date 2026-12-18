import std;
import compiled_boolean_async;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
namespace model = compiled_boolean_async; namespace q = async_tasks;
fn drain<P>(m: P&, out: q::Work[>..]&) { out.clear(); loop { let w, ok = q::take_work(m.scope); if !ok { break; } if w.kind == q::START { out.push(w); } } }
fn main() {
    var m = model::begin(17); var work: q::Work[>..] = [];
    assert(!model::complete(m, m.root.ticket, 200, "1"));
    assert(!model::complete(m, m.scope.work[m.scope.head].ticket, 200, "17"));
    assert(m.outcome.status == q::PENDING);
    print("PASS wire completion cannot resolve internal or undispatched computation tokens");
    drain(m, work); assert(work.len == 2);
    assert(model::complete(m, work[1].ticket, 200, "18")); assert(m.outcome.status == q::PENDING);
    assert(model::complete(m, work[0].ticket, 200, "17")); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 1);
    var out: u8[>..] = []; model::render(out, m); assert(out == "{\"status\":2,\"error\":0,\"value\":true}");
    print("PASS nested typed predicates, logical helpers and boolean print/diagnostics agree after suspension");
    // Compiler-order fixture: check=2, constant=3, choose=4.
    m = model::begin_arguments(2, [17, 100, 1]); drain(m, work); assert(work.len == 1);
    assert(model::complete(m, work[0].ticket, 200, "17")); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 0);
    print("PASS false is a completed boolean result rather than a pending sentinel");
    m = model::begin_arguments(3, [1]); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 1);
    m = model::begin_arguments(3, [0]); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 0);
    m = model::begin_arguments(4, [0]); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 9);
    print("PASS boolean arguments and integer results retain declared types across async calls");
    m = model::begin_arguments(2, [17, 100, 2]); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::INVALID); drain(m, work); assert(work.len == 0);
    m = model::begin_arguments(3, [-1]); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::INVALID);
    print("PASS generated entries reject noncanonical stored boolean parameters before dispatch");
}
