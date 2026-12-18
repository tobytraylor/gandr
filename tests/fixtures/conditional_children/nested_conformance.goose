import std;
import nested_model;
import nested_model_owner;
import async_tasks from "__TASKS__";
namespace model = nested_model; namespace owner = nested_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 0); assert(m.published.branches == 0); print("PASS nested parent is inactive without child work");
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 2); assert(m.current.branches == 3); for w in work { answer(m, w); }
    assert(m.published.branches == 3 && model::valid(m.published)); print("PASS nested child dispatches after parent mount");
    owner::stage(m, 1); owner::flush(m); gather(m, work); assert(work.len == 0); assert(m.published.branches == 1); print("PASS nested child retires with its own selector");
    let generation = owner::child(m, 2).generation; owner::stage(m, 1); owner::flush(m); gather(m, work); assert(work.len == 2); let stale = work[0]; for w in work { answer(m, w); }
    assert(m.published.branches == 3 && owner::child(m, 2).generation > generation); print("PASS nested child remounts with a fresh generation");
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 0); assert(m.published.branches == 0); assert(!owner::complete(m, stale.ticket, 200, "late")); print("PASS hiding parent retires nested work and rejects stale completion");
}
