import std;
import os;
import errored_model;
import errored_model_owner;
import async_tasks from "__TASKS__";
namespace model = errored_model; namespace owner = errored_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, status, body)); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn check(value: bool, label: const u8[:]) { assert(value); print("PASS ", label); }
fn html(m: const owner::Owner&) -> u8[>..] { var out: u8[>..] = []; model::html(out, m.published); return out; }
fn save(m: const owner::Owner&, path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn ready() -> owner::Owner { var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 4); all(m, work); assert(model::valid(m.published)); owner::published(m); return m; }
fn main() {
    let argv = args(); var work: q::Work[>..] = []; var m = owner::begin();
    check(m.has_view && model::renderable(m.published) && !model::valid(m.published), "pending shell is renderable but cannot resume");
    if argv.len > 1 { save(m, argv[1]); }
    check(owner::stage(m, 0) == 0, "hidden guarded content rejects events");
    gather(m, work); check(work.len == 4, "guard and sibling requests fan out before either completes");
    let stale = work[1]; answer(m, work[0], 500);
    check(m.published.error_visible == 1 && !model::valid(m.published), "first failure selects error while unrelated sibling is still pending");
    check(find(html(m), "network request failed") >= 0 && find(html(m), "Loading sibling") >= 0, "safe first-failure HTML coexists with independent loading");
    answer(m, work[2]); answer(m, work[3]);
    check(model::valid(m.published) && m.status == q::FAILED, "completed error image does not mark failed values ready");
    if argv.len > 2 { save(m, argv[2]); }
    gather(m, work); check(!owner::complete(m, stale.ticket, 200, "4"), "cancelled late completion cannot overwrite error state");
    var restored = owner::restore(m.published); gather(restored, work);
    check(work.len == 0 && restored.has_view && restored.published.error_visible == 1, "completed error restores without refetch or live task transfer");
    let old = m.published.error_generation;
    event(m, __EVENT_RETRY__); gather(m, work);
    check(work.len == 2 && m.published.error_visible == 1, "retry starts owned work and retains fallback");
    check(owner::stage(m, __EVENT_RETRY__) == 0, "duplicate reset during pending retry is rejected");
    answer(m, work[0], 500);
    check(m.published.error_generation > old && m.published.error_visible == 1, "failed retry renews fallback generation");
    check(owner::event_component(m, __EVENT_RETRY__, old) == 0, "old fallback generation cannot retry a later failure");
    gather(m, work); event(m, __EVENT_RETRY__); gather(m, work); check(work.len == 2, "fresh reset drains old attempts before restarting"); all(m, work);
    check(m.published.error_visible == 0 && model::valid(m.published), "successful retry reveals coherent content and clears public error");
    if argv.len > 3 { save(m, argv[3]); }
    check(owner::event_component(m, __EVENT_RETRY__, m.published.error_generation) == 0, "reset events reject after successful recovery");
    event(restored, __EVENT_RETRY__); gather(restored, work); check(work.len == 2, "restored error creates fresh frames only on reset"); all(restored, work); check(model::valid(restored.published) && restored.published.error_visible == 0, "restored error recovers normally"); owner::dispose(restored);
    owner::dispose(m); m = ready(); event(m, 0); check(m.published.v3 == 1, "local component state commits before failure");
    let sibling = owner::child(m, 4); event(m, __EVENT_FAIL__); gather(m, work);
    check(work.len == 2 && m.published.error_visible == 0, "refresh retains ready content until failure"); answer(m, work[0], 500);
    check(m.published.error_visible == 1 && m.published.v3 == 1 && model::valid(m.published), "fallback retains guarded local state and remains a valid completed image");
    event(m, 7); check(m.published.v2 == 1, "shell state publishes while guarded work has failed");
    event(m, 4); gather(m, work); check(work.len == 2, "unrelated sibling can refresh while error fallback is visible"); all(m, work);
    check(m.published.error_visible == 1 && owner::child(m, 4) == sibling, "sibling publication preserves guarded error and sibling lifetime");
    event(m, __EVENT_INPUT__); gather(m, work); check(work.len == 4, "shared input fans out replacement guard and sibling work"); all(m, work);
    check(m.published.error_visible == 0 && model::valid(m.published) && m.published.v3 == 1, "input recovery is coherent and preserves local state");
    var bad = m.published; bad.error_visible = 2; check(!model::valid(bad), "noncanonical error flags reject");
    bad = m.published; bad.error_generation = 0; check(!model::valid(bad), "invalid reset generation rejects");
    bad = m.published; bad.error_info.category = q::TRANSPORT; check(!model::valid(bad), "hidden public error bytes reject");
    bad = m.published; bad.error_visible = 1; bad.error_info.category = q::INVALID; check(!model::valid(bad), "unsafe error category rejects");
    owner::dispose(m); check(owner::stage(m, __EVENT_RETRY__) == 0, "disposed boundary rejects reset");
    m = ready(); let committed = m.published; event(m, __EVENT_INPUT__); gather(m, work); assert(work.len == 4);
    owner::stage(m, __EVENT_INPUT__); answer(m, work[0], 500); answer(m, work[2]); answer(m, work[3]);
    check(m.published.error_visible == 0 && m.published.v0 == committed.v0, "newer unflushed input prevents stale failure publication");
    owner::flush(m); gather(m, work); assert(work.len == 4); all(m, work);
    check(m.published.error_visible == 0 && m.published.v0 == 5 && m.published.error_generation == committed.error_generation, "superseded unpublished failure does not replace retained healthy DOM"); owner::dispose(m);
    m = ready(); event(m, 1); gather(m, work); assert(work.len == 2);
    m.jobs[0].program.scope.nodes[work[0].ticket.slot].due = m.now + 10;
    owner::advance(m, m.now + 10);
    check(m.published.error_visible == 1 && m.published.error_info.category == q::DEADLINE && model::valid(m.published), "deadline failures select a safe fallback without turning cancellation into failure"); owner::dispose(m);
}
