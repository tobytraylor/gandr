import std;
import legacy_model;
import legacy_model_owner;
import async_tasks from "__TASKS__";
namespace model = legacy_model; namespace owner = legacy_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn all(m: owner::Owner&, work: q::Work[>..]&) { for w in work { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); } }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 4); all(m, work); assert(m.status == q::SUCCEEDED);
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 2); all(m, work);
    owner::stage(m, __EVENT__); owner::flush(m); gather(m, work); assert(work.len == 4);
    all(m, work); assert(m.status == q::SUCCEEDED && m.published.v0 == 4 && m.published.v1 == 18 && m.published.v2 == 58);
    owner::dispose(m); print("PASS __LABEL__ reuses an earlier drained job before returning later sibling work without losing its wakeup");
}
