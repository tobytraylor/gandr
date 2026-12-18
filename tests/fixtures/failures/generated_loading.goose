import std;
import loading_model;
import loading_model_owner;
import async_tasks from "__TASKS__";
import async_tasks.failure_scopes;
import async_tasks.async_values;
namespace m = loading_model; namespace o = loading_model_owner; namespace q = async_tasks; namespace f = failure_scopes; namespace av = async_values;
fn gather(owner: o::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = o::take_work(owner); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(owner: o::Owner&, w: q::Work, status: i32 = 200) { var body: u8[>..] = []; format(body, w.request.key); assert(o::complete(owner, w.ticket, status, body)); }
fn event(owner: o::Owner&, id: i32) { o::stage(owner, id); o::flush(owner); }
fn main() {
    var owner = o::begin(); var work: q::Work[>..] = []; gather(owner, work); assert(work.len == 2);
    let first = o::failure(owner, 6); assert(first.phase == f::PHASE_PENDING && first.component.slot == 3 && first.state_id > 0);
    answer(owner, work[0], 500); let failed = o::failure(owner, 6); let info, visible = f::public(failed);
    assert(owner.status == q::FAILED && failed.phase == f::PHASE_FAILED && visible && info.category == q::TRANSPORT && info.code == 0 && av::view(info.message) == "The network request failed.");
    print("PASS generated initial failure retains a safe per-job record while native shell/fallback remains usable");
    let cap, ok = f::reset_cap(failed, owner.children); assert(ok); assert(o::reset_failure(owner, 6, cap));
    assert(!o::reset_failure(owner, 6, cap)); gather(owner, work); assert(work.len == 2);
    let retry = o::failure(owner, 6); let old, held = f::public(retry); assert(retry.attempt == 2 && held && old == info);
    assert(!o::complete(owner, failed.error.origin, 200, "999")); for w in work { answer(owner, w); } assert(m::valid(owner.published) && owner.published.v6 == 94);
    let ready = o::failure(owner, 6); let cleared, has = f::public(ready); assert(ready.phase == f::PHASE_READY && !has && ready.public.message.len == 0);
    assert(!o::reset_failure(owner, 6, cap)); print("PASS generated scoped reset retries first-readiness failure and clears its public record only after success");
    event(owner, 2); gather(owner, work); assert(work.len == 2); answer(owner, work[0], 500); let next = o::failure(owner, 6); assert(next.attempt == 3 && owner.published.v6 == 94);
    let next_cap, next_ok = f::reset_cap(next, owner.children); assert(next_ok); event(owner, 7); assert(owner.published.v2 == 1);
    assert(o::reset_failure(owner, 6, next_cap)); gather(owner, work); assert(work.len == 2); for w in work { answer(owner, w); } assert(owner.published.v5 == 1 && owner.published.v6 == 98);
    print("PASS failed refresh keeps existing diagnostic-view behavior while unrelated shell writes and recovery remain coherent");
    event(owner, 4); gather(owner, work); assert(work.len == 2); answer(owner, work[0], 500); let details = o::failure(owner, 4); assert(details.phase == f::PHASE_FAILED && details.component.slot == 2);
    let details_cap, details_ok = f::reset_cap(details, owner.children); assert(details_ok); event(owner, 2); gather(owner, work); assert(work.len == 2); for w in work { answer(owner, w); } assert(owner.published.v6 == 102 && o::failure(owner, 4).phase == f::PHASE_FAILED);
    assert(!o::reset_failure(owner, 6, details_cap)); assert(o::reset_failure(owner, 4, details_cap)); gather(owner, work); assert(work.len == 2); for w in work { answer(owner, w); } assert(owner.published.v4 == 14 && m::valid(owner.published));
    print("PASS one failed component does not overwrite or reset an independent sibling failure record");
    event(owner, 1); gather(owner, work); assert(work.len == 2); answer(owner, work[0], 500); let removed = o::failure(owner, 4); let removed_cap, removed_ok = f::reset_cap(removed, owner.children); assert(removed_ok);
    event(owner, 5); gather(owner, work); assert(o::failure(owner, 4).phase == f::PHASE_FREE && !o::reset_failure(owner, 4, removed_cap));
    event(owner, 4); gather(owner, work); assert(work.len == 2); let remounted = o::failure(owner, 4); assert(remounted.state_id != removed.state_id && remounted.component.generation > removed.component.generation);
    assert(!o::reset_failure(owner, 4, removed_cap)); for w in work { answer(owner, w); } assert(m::valid(owner.published));
    print("PASS conditional disposal closes failure ownership and remount rejects the old fallback reset capability");
    event(owner, 1); gather(owner, work); let stale = work[0]; event(owner, 6); gather(owner, work); assert(work.len == 4); assert(!o::complete(owner, stale.ticket, 200, "999")); for w in work { answer(owner, w); } assert(owner.published.v1 == 4 && m::valid(owner.published));
    assert(o::failure(owner, 4).phase == f::PHASE_READY && o::failure(owner, 6).phase == f::PHASE_READY);
    print("PASS superseding a pending attempt cancels stale work without publishing an application failure");
    event(owner, 1); gather(owner, work); answer(owner, work[0], 500); let queued = o::failure(owner, 4); let queued_cap, queued_ok = f::reset_cap(queued, owner.children); assert(queued_ok);
    o::stage(owner, 6); assert(!o::reset_failure(owner, 4, queued_cap)); gather(owner, work); assert(work.len == 4); for w in work { answer(owner, w); } assert(owner.published.v1 == 5 && m::valid(owner.published));
    print("PASS a newer queued input invalidates the old reset before starting any duplicate retry");
    let last = o::failure(owner, 6); o::dispose(owner); assert(o::failure(owner, 6).phase == f::PHASE_FREE && !o::reset_failure(owner, 6, cap));
    assert(last.component.slot == 3); print("PASS root disposal retires job failure records and reset authority");
}
