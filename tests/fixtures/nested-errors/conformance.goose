import std;
import os;
import nested_error_model;
import nested_error_model_owner;
import async_tasks from "__TASKS__";
namespace model = nested_error_model; namespace owner = nested_error_model_owner; namespace q = async_tasks;
var m = owner::empty();
fn check(ok: bool, label: const u8[:]) { assert(ok); print("PASS ", label); }
fn gather() -> q::Work[>..] { var work: q::Work[>..] = []; loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } return work; }
fn answer(work: const q::Work[:], status: i32 = 200) { for w in work { var body: u8[>..] = []; format(body, w.request.key); owner::complete(m, w.ticket, status, body); } }
fn act(id: i32) { owner::stage(m, id); owner::flush(m); }
fn fresh() { if m.children.identity != 0 { owner::dispose(m); } m = owner::begin(); let work = gather(); assert(work.len == 6); answer(work); assert(model::valid(m.published) && m.published.error_visible == 0); }
fn save(path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn initial_cases() {
    let argv = args(); m = owner::begin(); let initial = gather(); check(initial.len == 6, "all three scopes start independent work before first readiness"); if argv.len > 1 { save(argv[1]); }
    answer(initial); check(model::valid(m.published) && m.published.v3 == 14 && m.published.v5 == 54 && m.published.v7 == 94, "three scopes publish a coherent valid success image"); if argv.len > 2 { save(argv[2]); }
    act(0); act(3); check(m.published.v4 == 1 && m.published.v6 == 1, "inner and sibling local state update independently");
    act(5); let failed = gather(); check(failed.len == 2, "inner input starts only its two requests"); owner::complete(m, failed[0].ticket, 500, "private transport detail"); check(m.published.error_visible == 2 && model::valid(m.published), "nearest inner boundary handles failure without selecting its parent");
    check(m.published.v3 == 14 && m.published.v7 == 94 && m.published.v6 == 1, "inner failure retains outer and sibling data and state");
    check(m.published.error_info[1].code == 0 && m.published.error_info[0].category == 0, "safe error cells remain isolated and redact private detail");
    check(!owner::complete(m, failed[1].ticket, 200, "999"), "inner failure cancels and rejects late exclusively owned work"); if argv.len > 3 { save(argv[3]); }
    let inner_handle = owner::child(m, 3); let old_inner_epoch = m.published.error_generation[1];
    act(1); let retry = gather(); check(retry.len == 2 && m.published.error_visible == 2, "inner retry retains its fallback while new work is pending"); check(owner::stage(m, 1) == 0, "a retry in flight rejects duplicate reset authority");
    answer(retry); check(m.published.error_visible == 0 && model::valid(m.published) && m.published.v4 == 1, "successful inner retry restores content without resetting its local state");
    var stale = inner_handle; stale.generation = old_inner_epoch; check(owner::stage_scoped(m, 1, stale) == 0, "retired fallback reset cannot run after recovery");
}
fn ancestor_cases() {
    act(6); answer(gather()); act(5); let inner_work = gather(); owner::complete(m, inner_work[0].ticket, 500, ""); check(m.published.error_visible == 2, "inner can fail again after a repaired source");
    let held_inner = m.published.error_generation[1]; act(7); let outer_work = gather();
    check(outer_work.len == 2 && m.error_latched == 2 && (m.failed & 32) != 0 && m.published.error_generation[1] == held_inner, "outer input change preserves an independent failed child without refetching it");
    owner::complete(m, outer_work[0].ticket, 500, "");
    check((m.published.error_visible & 1) != 0 && model::valid(m.published), "an outer-owned failure replaces its entire guarded output");
    check(m.published.error_generation[1] > held_inner, "ancestor failure revokes descendant fallback generations");
    var hidden = owner::child(m, 3); hidden.generation = m.published.error_generation[1]; check(owner::stage_scoped(m, 1, hidden) == 0, "a hidden descendant fallback rejects reset even with its current epoch");
    check(!owner::visible(m, 2) && !owner::visible(m, 3) && owner::visible(m, 5), "ancestor failure hides descendants while preserving sibling event authority");
    act(2); let recovery = gather(); check(recovery.len == 4 && m.published.error_visible != 0, "outer reset restarts failed descendants while retaining the parent fallback");
    var own: q::Work[>..] = []; var child: q::Work[>..] = []; for w in recovery { if w.request.key >= -3 { own.push(w); } else { child.push(w); } }
    assert(own.len == 2 && child.len == 2); answer(own); check((m.published.error_visible & 1) != 0, "parent retry does not release against a retained old child error");
    owner::complete(m, child[0].ticket, 500, ""); check(m.published.error_visible == 2 && model::valid(m.published), "a newly handled child failure allows the recovered parent content to reveal");
    check(m.published.v6 == 1 && m.published.v4 == 1, "ancestor retry preserves retained descendant and sibling local state");
    var stale = owner::child(m, 3); stale.generation = held_inner; check(owner::stage_scoped(m, 1, stale) == 0, "pre-ancestor descendant reset remains stale after parent recovery");
}
fn sibling_cases() {
    act(9); let peer = gather(); owner::complete(m, peer[0].ticket, 500, ""); check(m.published.error_visible == 6 && model::valid(m.published), "independent sibling boundaries can retain distinct failures simultaneously");
    let peer_epoch = m.published.error_generation[2]; act(1); let only_inner = gather(); check(only_inner.len == 2 && m.published.error_generation[2] == peer_epoch, "retrying the inner boundary does not restart or renew the sibling failure"); answer(only_inner); check(m.published.error_visible == 4, "inner recovers while the sibling fallback remains");
    act(4); let peer_retry = gather(); check(peer_retry.len == 2, "sibling reset starts only sibling-owned requests"); answer(peer_retry); check(m.published.error_visible == 0 && model::valid(m.published), "sibling recovers independently");
}
fn lifetime_cases() {
    // An unpublished failure must not replace healthy content after a newer write.
    fresh(); act(5); let old = gather(); owner::stage(m, 6); owner::complete(m, old[0].ticket, 500, ""); check(m.published.error_visible == 0, "newer unflushed input prevents stale fallback publication"); owner::flush(m); answer(gather()); check(m.published.error_visible == 0 && model::valid(m.published), "superseding the unpublished failure returns to healthy committed metadata");
    fresh(); act(5); let closing = gather(); owner::dispose(m); check(!owner::complete(m, closing[0].ticket, 500, "") && owner::stage(m, 1) == 0, "disposal rejects late failures and reset authority");
    for iteration in 12 { fresh(); act(5); let batch = gather(); owner::complete(m, batch[0].ticket, 500, ""); act(6); answer(gather()); assert(model::valid(m.published) && m.published.error_visible == 0); }
    check(true, "repeated nested failure and source repair reuse bounded owned storage"); owner::dispose(m);
}

fn reject_image(s: const model::State&, name: const u8[:]) {
    check(!model::valid(s), name); let argv = args(); if argv.len > 4 { let image: model::State[1] = [s]; assert(write_file(str(argv[4], "/bad-", name, ".bin"), image.to_bytes())); }
}
fn image_cases() {
    let good = m.published; var s = good; s.error_visible = 8; reject_image(s, "error-mask");
    s = good; s.error_generation[1] = 0; reject_image(s, "epoch");
    s = good; s.error_info[1].code = 1; reject_image(s, "inactive-info");
    s = good; s.ready |= 1 as u64 << 63; reject_image(s, "ready-mask");
    s = good; s.ready &= ~128; reject_image(s, "unhandled-sibling");
    s = good; s.loading_content |= 8; reject_image(s, "loading-mask");
    s = good; s.schema ^= 1; reject_image(s, "schema");
    s = good; s.error_visible = 2; s.error_info[1].category = q::TRANSPORT; s.error_info[1].code = -1; reject_image(s, "negative-code");
    s.error_info[1].code = 0; s.error_info[1].category = q::INVALID; reject_image(s, "private-category");
    s.error_info[1].category = q::TRANSPORT; s.error_info[1].message.len = 257; reject_image(s, "message-length");
    s.error_info[1].message.len = 1; s.error_info[1].message.bytes[0] = 255; reject_image(s, "message-utf8");
    s.error_info[1].message.bytes[0] = 'x'; s.error_info[1].message.bytes[255] = 1; reject_image(s, "message-tail");
}

fn restored_cases() {
    for order in 2 {
        owner::dispose(m); m = owner::begin(); act(7); let initial = gather(); assert(initial.len == 6);
        for w in initial { if w.request.key == -3 { owner::complete(m, w.ticket, 500, ""); } }
        for w in initial { if w.request.key >= 23 { answer([w]); } }
        check(model::valid(m.published) && m.published.error_visible == 1, "initial parent failure yields a completed image with cancelled child work");
        if order == 0 { let argv = args(); if argv.len > 4 { save(str(argv[4], "/parent-error.bin")); } }
        let state = m.published; owner::dispose(m); m = owner::restore(state); act(8); let work = gather();
        check(work.len == 4, "input repair of restored parent starts cancelled descendants without reviving old tasks");
        if order == 0 {
            for w in work { if w.request.key < 10 { answer([w]); } }
            check(m.published.error_visible == 1 && m.status == q::PENDING, "parent-first recovery retains its publication lane while child work is pending");
            for w in work { if w.request.key >= 10 { answer([w]); } }
        } else { for w in work { if w.request.key >= 10 { answer([w]); } } for w in work { if w.request.key < 10 { answer([w]); } } }
        check(model::valid(m.published) && m.published.error_visible == 0 && m.status == q::SUCCEEDED, "restored parent recovers in either completion order with no phantom child failure");
    }
}

fn main() { initial_cases(); ancestor_cases(); sibling_cases(); image_cases(); restored_cases(); lifetime_cases(); }
