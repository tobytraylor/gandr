import std;
import compiled_zero_async;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_tasks.async_values;
namespace model = compiled_zero_async; namespace q = async_tasks; namespace av = async_values;
fn drain<P>(m: P&, out: q::Work[>..]&) { out.clear(); loop { let w, ok = q::take_work(m.scope); if !ok { break; } if w.kind == q::START { out.push(w); } } }
fn main() {
    var m = model::begin(11); var work: q::Work[>..] = []; drain(m, work);
    assert(work.len == 3 && m.outcome.status == q::PENDING);
    print("PASS zero-argument async calls fan out with independent ordinary calls");
    for i in work.len { let w = work[work.len - 1 - i]; var body: u8[>..] = []; format(body, w.request.key); assert(model::complete(m, w.ticket, 200, body)); }
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 26);
    print("PASS zero-argument pure helpers and nested async results agree after out-of-order completion");
    // Source declaration order: external=0, pure helper=1, fetchDefaults=2.
    m = model::begin_arguments(2, []); drain(m, work); assert(work.len == 2 && work[0].request.key + work[1].request.key == 15);
    for w in work { var body: u8[>..] = []; format(body, w.request.key); assert(model::complete(m, w.ticket, 200, body)); }
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 15);
    print("PASS zero-argument generated entries accept an empty argument slice");
    m = model::begin_arguments(2, [0]); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::INVALID); drain(m, work); assert(work.len == 0);
    print("PASS a supplied dummy argument fails before zero-argument work is dispatched");
    m = model::begin_arguments(3, []); assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 0);
    m = model::begin_arguments(4, []); let title = av::get_text(m.payloads, m.outcome.value); assert(m.outcome.status == q::SUCCEEDED && av::view(title) == "Gandr");
    print("PASS zero-argument false and owned text results are successful ready data");
    m = model::begin_arguments(2, []); drain(m, work); let stale = work[1].ticket; assert(model::complete(m, work[0].ticket, 503, ""));
    assert(m.outcome.status == q::FAILED && !m.scope.active && !model::complete(m, stale, 200, "8"));
    print("PASS zero-argument failures cancel owned siblings and reject late completions");
    m = model::begin_arguments(2, [], 0, 10); drain(m, work); assert(model::advance(m, 11)); assert(m.outcome.status == q::TIMED_OUT);
    print("PASS zero-argument invocations retain their existing deadline semantics");
    m = model::begin_arguments(2, []); drain(m, work); model::dispose(m); assert(m.outcome.status == q::CANCELLED && !model::complete(m, work[0].ticket, 200, "7"));
    print("PASS zero-argument invocations remain owned and cancellable");
}
