import std;
import dependency_focus_model_owner;
import async_tasks from "../../../packages/runtime/tasks";
namespace owner = dependency_focus_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 6); assert(owner::complete(m, work[0].ticket, 200, "6")); owner::published(m);
    owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 1); let stale = work[0].ticket;
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 0 && m.current.v1 == 1);
    print("PASS unrelated focus write keeps a refresh whose input comes through a memo");
    owner::stage(m, 3); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 8); assert(!owner::complete(m, stale, 200, "999"));
    let current = work[0].ticket; owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 0 && owner::complete(m, current, 200, "8"));
    assert(m.published.v0 == 4 && m.published.v1 == 0 && m.published.v3 == 8);
    owner::dispose(m); print("PASS changed transitive async inputs still cancel superseded work and retain later local writes during its replacement");
}
