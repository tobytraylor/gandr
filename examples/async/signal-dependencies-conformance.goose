import std;
import async_dependency_model;
import async_dependency_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace view = async_dependency_model_owner; namespace q = async_tasks;
fn drain(m: view::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = view::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: view::Owner&, work: const q::Work[:]) { for w in work { var text: u8[>..] = []; format(text, w.request.key); assert(view::complete(m, w.ticket, 200, text)); } }
fn main() {
    var m = view::begin(); var work: q::Work[>..] = []; drain(m, work);
    assert(work.len == 2 && work[0].request.key == 2 && work[1].request.key == 3); answer(m, work); drain(m, work);
    assert(work.len == 2 && work[0].request.key == 11 && work[1].request.key == 12); answer(m, work);
    assert(m.published.v1 == 10 && m.published.v2 == 11 && m.published.v3 == 46 && m.published.v4 == 56);
    print("PASS async signal dependencies through synchronous memos start only after ready arguments");
    drain(m, work); view::stage(m, 0); view::flush(m); drain(m, work);
    assert(work.len == 2 && m.published.v0 == 2); answer(m, work); drain(m, work);
    assert(work.len == 2 && work[0].request.key == 15 && work[1].request.key == 16); answer(m, work);
    assert(m.published.v0 == 3 && m.published.v1 == 14 && m.published.v3 == 62 && m.published.v4 == 76);
    print("PASS invalidation propagates through an unavailable memo to its downstream async signal");
    drain(m, work); assert(view::refresh(m, 1)); drain(m, work);
    assert(work.len == 2 && work[0].request.key == 3 && work[1].request.key == 4);
    let first = work[0]; let second = work[1];
    view::stage(m, 1); view::flush(m); drain(m, work);
    assert(work.len == 0 && m.status == q::PENDING);
    assert(m.published.v1 == 14 && m.published.v4 == 76 && m.published.v5 == 0);
    assert(view::complete(m, first.ticket, 200, "10")); answer(m, [second]);
    drain(m, work);
    assert(work.len == 2 && work[0].request.key == 29 && work[1].request.key == 30);
    assert(m.published.v1 == 14 && m.published.v4 == 76 && m.published.v5 == 0);
    answer(m, work[..1]); assert(m.published.v4 == 76 && m.published.v5 == 0);
    answer(m, work[1..]);
    assert(m.published.v1 == 28 && m.published.v4 == 146 && m.published.v5 == 1);
    print("PASS a staged downstream refresh and unrelated write retain in-flight upstream work and publish together");
    var other = view::begin(); drain(other, work); assert(work.len == 2 && other.published.v0 == 2 && m.published.v0 == 3);
    view::dispose(other); assert(m.published.v0 == 3 && !m.closed);
    print("PASS separate generated owner instances preserve independent state and disposal");
}
