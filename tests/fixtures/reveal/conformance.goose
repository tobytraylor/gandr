import std;
import os;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
const ORDER: i32 = __ORDER__; const COLLAPSED: bool = __COLLAPSED__;
fn check(value: bool, label: const u8[:]) { assert(value); print("PASS ", label); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, status, body)); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn html(m: const owner::Owner&) -> u8[>..] { var out: u8[>..] = []; model::html(out, m.published); return out; }
fn save(m: const owner::Owner&, path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn main() {
    let argv = args(); var m = owner::begin(); var work: q::Work[>..] = [];
    check(m.has_view && model::renderable(m.published) && !model::valid(m.published), "initial shell is renderable while pending images reject");
    if argv.len > 1 { save(m, argv[1]); }
    var invalid = owner::restore(m.published); check(invalid.closed, "pending snapshot cannot reactivate owners");
    gather(m, work); check(work.len == 2, "only the mounted independent sibling starts initially"); all(m, work);
    check(model::valid(m.published) && m.published.loading_content == 4, "completed hidden-group SSR is valid");
    if argv.len > 2 { save(m, argv[2]); }
    var restored = owner::restore(m.published); gather(restored, work); check(work.len == 0, "completed SSR resumes without refetch"); owner::dispose(restored);
    event(m, 6); gather(m, work); check(work.len == 4, "all ordered slots dispatch their requests before either completes");
    check(m.published.loading_content == 4 && owner::stage(m, 0) == 0 && owner::stage(m, 2) == 0, "first readiness hides both content owners and rejects their events");
    check(find(html(m), "Loading first") >= 0 && ((find(html(m), "Loading second") < 0) == (ORDER == 1 && COLLAPSED)), "collapsed is consulted only for sequential fallback tails");
    all(m, work[2..]);
    check(m.published.v6 == 54 && m.published.loading_content == (if ORDER == 3 { 6 } else { 4 }), "a fast later slot computes immediately but reveals only under the selected policy");
    check(owner::visible(m, 3) == (ORDER == 3) && !owner::visible(m, 2), "visibility and event ownership follow release order rather than completion");
    event(m, 8); check(m.published.v2 == 1, "shell writes publish while the first slot waits");
    let first = work[0]; let second = work[1]; event(m, 4); gather(m, work); check(work.len == 2, "independent sibling refreshes while ordered slots wait"); all(m, work);
    check(m.published.v7 == 1 && m.published.v8 == 166, "unrelated sibling state publishes independently");
    answer(m, first); answer(m, second);
    check(m.published.loading_content == 7 && model::valid(m.published), "the missing frontier releases all eligible slots coherently");
    if argv.len > 3 { save(m, argv[3]); }
    let generation = owner::child(m, 2); event(m, 0); gather(m, work); check(work.len == 2 && m.published.v3 == 0 && m.published.v4 == 14 && m.published.loading_content == 7, "refresh retains content and does not reapply first-reveal gating"); all(m, work);
    check(m.published.v3 == 1 && m.published.v4 == 18 && owner::child(m, 2) == generation, "refresh preserves local ownership and publishes data together");
    var bad = m.published; bad.loading_content = 6;
    check(model::renderable(bad) == (ORDER == 3), "snapshot validation rejects sequential holes and partial together groups");
    event(m, 6); check(m.published.loading_content == 4 && model::valid(m.published), "closing the group clears its released slots");
    event(m, 6); gather(m, work); let stale = work[0]; let old = owner::child(m, 2); all(m, work[2..]); event(m, 6);
    check(!owner::complete(m, stale.ticket, 200, "999") && owner::stage_scoped(m, 0, old) == 0, "removal cancels old work and rejects stale results and events");
    event(m, 6); gather(m, work); check(work.len == 4 && m.published.loading_content == 4 && owner::child(m, 2).generation > old.generation, "remount starts fresh ownership and resets ordering"); all(m, work);
    check(m.published.v3 == 0 && m.published.loading_content == 7, "new lifetime has fresh local state and coherent release");
    event(m, 7); gather(m, work); check(work.len == 4 && m.published.v1 == 3 && m.published.loading_content == 7, "shared refresh starts both slots without replacing the committed view"); all(m, work[2..]);
    check(m.published.v1 == 3, "shared source remains held until all affected ready content can publish"); all(m, work[..2]); check(m.published.v1 == 4 && model::valid(m.published), "shared refresh commits one coherent view");
    event(m, 6); event(m, 6); gather(m, work); owner::stage(m, 7); all(m, work);
    check(m.published.loading_content == 4, "newer unflushed input prevents a stale first release");
    owner::flush(m); gather(m, work); check(work.len == 4, "the replacement input starts fresh concurrent work"); all(m, work);
    check(m.published.v1 == 5 && m.published.loading_content == 7, "replacement input releases the current coherent generation");
    event(m, 6); event(m, 6); gather(m, work); answer(m, work[0], 500);
    check(m.status == q::FAILED && m.published.loading_content == 4, "first-readiness failure remains diagnostic rather than releasing incomplete content");
    event(m, 8); check(m.published.v2 == 2, "a failed group leaves unrelated shell state usable");
    event(m, 6); event(m, 6); gather(m, work); check(work.len == 4, "remount can recover a failed group without revived requests"); all(m, work); check(model::valid(m.published), "recovered group has a valid completed image");
    owner::dispose(m); check(owner::stage(m, 6) == 0, "root disposal revokes group events and owned work");
}
