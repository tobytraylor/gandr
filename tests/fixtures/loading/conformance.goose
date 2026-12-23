import std;
import os;
import loading_model;
import loading_model_owner;
import async_tasks from "__TASKS__";
namespace model = loading_model; namespace owner = loading_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) {
    var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, status, body));
}
fn all(m: owner::Owner&, work: q::Work[>..]&) { for w in work { answer(m, w); } }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn ready() -> owner::Owner {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 2); all(m, work);
    assert(m.has_view && m.status == q::SUCCEEDED && model::valid(m.published)); owner::published(m); return m;
}
fn html(m: const owner::Owner&) -> u8[>..] { var out: u8[>..] = []; model::html(out, m.published); return out; }
fn save(m: const owner::Owner&, path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn main() {
    let argv = args(); var first = owner::begin();
    assert(first.has_view && first.status == q::PENDING && model::renderable(first.published) && !model::valid(first.published));
    assert(find(html(first), "Loading sibling") >= 0 && first.published.loading_content == 0);
    if argv.len > 1 { save(first, argv[1]); }
    var invalid = owner::restore(first.published); assert(invalid.closed && invalid.error.kind == q::INVALID);
    print("PASS first readiness renders a synchronous shell/fallback but pending images cannot resume");
    assert(owner::stage(first, 2) == 0 && !owner::refresh(first, 6)); var work: q::Work[>..] = []; gather(first, work); assert(work.len == 2);
    answer(first, work[0]); assert(first.published.loading_content == 0); answer(first, work[1]);
    assert(first.published.loading_content == 2 && first.published.v6 == 94 && model::valid(first.published));
    print("PASS hidden content cannot receive events and all required work must finish before first reveal");
    if argv.len > 2 { save(first, argv[2]); }
    var restored = owner::restore(first.published); gather(restored, work); assert(work.len == 0 && restored.has_view); owner::dispose(restored);
    print("PASS completed hidden-branch SSR state restores without restarting boundary work");
    var m = ready(); let sibling = owner::child(m, 3); event(m, 4); gather(m, work); assert(work.len == 2);
    let pending0 = work[0]; let pending1 = work[1]; let child = owner::child(m, 2);
    assert(m.published.branches == 1 && m.published.v0 == 1 && m.published.loading_content == 2 && !owner::visible(m, 2));
    assert(find(html(m), "Loading details") >= 0 && find(html(m), "Loading sibling") < 0);
    assert(owner::stage_scoped(m, 0, child) == 0 && !owner::refresh(m, 4));
    print("PASS conditional mounting immediately publishes its fallback without recreating its pending child");
    event(m, 7); assert(m.published.v2 == 1 && m.status == q::PENDING);
    event(m, 2); gather(m, work); assert(work.len == 2); all(m, work);
    assert(m.published.v5 == 1 && m.published.v6 == 98 && m.published.loading_content == 2 && owner::child(m, 3).generation == sibling.generation);
    answer(m, pending0); assert(m.published.loading_content == 2); answer(m, pending1);
    assert(m.published.loading_content == 3 && m.published.v4 == 14 && owner::child(m, 2).generation == child.generation && model::valid(m.published));
    assert(find(html(m), "Loading details") < 0);
    print("PASS shell and sibling progress independently while first reveal preserves the existing child generation");
    if argv.len > 3 { save(m, argv[3]); }
    var open = owner::restore(m.published); gather(open, work); assert(work.len == 0 && open.published.loading_content == 3); owner::dispose(open);
    print("PASS completed visible-boundary SSR state restores without refetch or losing its generation");
    event(m, 0); gather(m, work); assert(work.len == 2 && m.published.loading_content == 3 && m.published.v3 == 0 && m.published.v4 == 14);
    assert(find(html(m), "Loading details") < 0); all(m, work); assert(m.published.v3 == 1 && m.published.v4 == 18);
    print("PASS input-driven refresh holds the committed content instead of returning to fallback");
    event(m, 1); gather(m, work); assert(work.len == 2 && m.published.loading_content == 3); all(m, work);
    assert(m.published.v4 == 18 && m.status == q::SUCCEEDED);
    print("PASS same-input refresh uses existing owned jobs and retains ready content");
    event(m, 6); gather(m, work); assert(work.len == 4 && m.published.v1 == 3);
    answer(m, work[0]); answer(m, work[1]); assert(m.published.v1 == 3 && m.published.v4 == 18 && m.published.v6 == 98);
    answer(m, work[2]); answer(m, work[3]); assert(m.published.v1 == 4 && m.published.v4 == 22 && m.published.v6 == 102 && m.published.loading_content == 3);
    print("PASS shared input publishes both ready boundaries coherently after concurrent execution");
    event(m, 1); gather(m, work); answer(m, work[0], 500);
    assert(m.status == q::FAILED && m.published.v4 == 22 && m.published.loading_content == 3 && find(html(m), "Loading details") < 0);
    event(m, 1); gather(m, work); assert(work.len == 2); all(m, work); assert(m.status == q::SUCCEEDED && m.published.v4 == 22);
    print("PASS failed refresh retains content and an explicit retry recovers without an error/fallback API");
    event(m, 1); gather(m, work); let obsolete = work[0]; event(m, 5); gather(m, work);
    assert(m.published.branches == 0 && m.published.loading_content == 2 && owner::stage_scoped(m, 0, child) == 0 && !owner::complete(m, obsolete.ticket, 200, "999"));
    event(m, 4); gather(m, work); assert(work.len == 2 && m.published.loading_content == 2 && find(html(m), "Loading details") >= 0);
    assert(owner::child(m, 2).generation > child.generation && m.current.v3 == 0); all(m, work);
    assert(m.published.loading_content == 3 && m.published.v3 == 0 && m.published.v4 == 18);
    print("PASS disposal cancels exclusive work and remount resets readiness/local state with a fresh generation");
    event(m, 5); gather(m, work); event(m, 4); gather(m, work); let before_hide = work[0];
    event(m, 5); gather(m, work); assert(m.published.branches == 0 && !owner::complete(m, before_hide.ticket, 200, "999"));
    print("PASS removing a first-readiness fallback rejects its outstanding work and leaves its sibling live");
    event(m, 4); gather(m, work); owner::stage(m, 6); all(m, work);
    assert(m.published.loading_content == 2 && m.writes.mask != 0); owner::flush(m); gather(m, work); assert(work.len == 4); all(m, work);
    assert(m.published.loading_content == 3 && m.published.v1 == 5 && m.published.v4 == 22 && m.published.v6 == 106);
    print("PASS newer unflushed input prevents a stale first reveal and survives into the coherent replacement");
    event(m, 5); gather(m, work); event(m, 4); gather(m, work); answer(m, work[0], 500);
    assert(m.status == q::FAILED && m.published.loading_content == 2 && find(html(m), "Loading details") >= 0);
    event(m, 5); gather(m, work); event(m, 4); gather(m, work); all(m, work); assert(m.status == q::SUCCEEDED && m.published.loading_content == 3);
    print("PASS first-readiness failure is diagnostic-only and remount can recover without reviving stale results");
    for i in 10 { event(m, 5); gather(m, work); event(m, 4); gather(m, work); assert(work.len == 2 && m.published.loading_content == 2); all(m, work); assert(model::valid(m.published)); }
    print("PASS repeated mount/fallback/reveal cycles renew lifetimes within bounded storage");
    var bad = m.published; bad.loading_content |= 4; assert(!model::renderable(bad) && !model::valid(bad));
    bad = m.published; bad.loading_content = 0; assert(!model::valid(bad));
    bad = m.published; bad.ready &= ~16; assert(!model::renderable(bad) && !model::valid(bad));
    event(m, 5); gather(m, work); bad = m.published; bad.loading_content |= 1; assert(!model::renderable(bad));
    bad = m.published; bad.ready |= (1 as u64) << 63; assert(!model::renderable(bad)); owner::dispose(m); owner::dispose(first);
    print("PASS malformed boundary flags, inactive content and incomplete revealed images reject");
}
