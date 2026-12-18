import std;
import legacy_model;
import legacy_model_owner;
import async_tasks from "__TASKS__";
import async_tasks.failure_scopes;
namespace model = legacy_model; namespace owner = legacy_model_owner; namespace q = async_tasks; namespace f = failure_scopes;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) { var text: u8[>..] = []; format(text, w.request.key); assert(owner::complete(m, w.ticket, status, text)); }
fn main() {
    var fresh = owner::empty(); assert(owner::advance(fresh, 0)); var before: q::Work[>..] = []; gather(fresh, before); assert(before.len == 0 && fresh.children.identity == 0 && !fresh.has_view);
    print("PASS pre-resumption clock advancement starts no jobs before the owner lifetime exists");
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 4); answer(m, work[0], 500); assert(!m.has_view);
    let failed = owner::failure(m, 1); let cap, ok = f::reset_cap(failed, m.children); assert(ok && failed.component.slot == 0);
    assert(owner::reset_failure(m, 1, cap)); gather(m, work); assert(work.len == 4); for w in work { answer(m, w); } assert(m.has_view && model::valid(m.published));
    print("PASS legacy single-component owner recovers its first failure without a prior committed view");
    assert(!owner::reset_failure(m, 1, cap)); owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 2); answer(m, work[0], 500);
    let newer = owner::failure(m, 1); assert(newer.phase == f::PHASE_FAILED && newer.attempt > failed.attempt);
    let next, next_ok = f::reset_cap(newer, m.children); assert(next_ok && owner::reset_failure(m, 1, next)); gather(m, work); for w in work { answer(m, w); } assert(model::valid(m.published));
    owner::dispose(m); assert(owner::failure(m, 1).phase == f::PHASE_FREE); print("PASS single-component failure/reset generations and disposal use the canonical runtime");
}
