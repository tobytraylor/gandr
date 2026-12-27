import std;
import regions;
import renderer;
import demo;
import async_tasks from "../tasks";
namespace r = regions;
namespace v = region_renderer;
namespace d = region_demo;
namespace q = async_tasks;
var checks: i64 = 0;
fn checked(name: const u8[:]) { checks++; print("PASS ", name); }
fn eq(a: const u8[:], b: const u8[:]) -> bool {
    if a.len != b.len { return false; } for c, i in a { if c != b[i] { return false; } } return true;
}
struct Counter { value: i32 = 0, end: i32 = 8 }
fn init(s: r::Runtime&, h: r::OutputHandle, end: i32) -> Counter { Counter { end: end } }
fn produce(s: r::Runtime&, f: Counter&, h: r::OutputHandle) {
    let result = r::emit(s, h, r::text(str(f.value)));
    if result == r::OK { f.value++; if f.value == f.end { r::finish(s, h); } else { r::wake(s, h); } }
}
fn identity() {
    var s = r::runtime(); var pool = r::frames(s, Counter {});
    let a = r::output(s, pool, r::OutputHandle {}, 8, init);
    let b = r::output(s, pool, a, 8, init);
    assert(r::live(s, a) && r::live(s, b) && s.items == 0 && s.entries[a.slot].ready && s.entries[b.slot].ready);
    checked("invocation returns live parent and child identities before any output");
    assert(r::emit(s, a, r::child(b)) == r::OK);
    assert(r::emit(s, a, r::child(b)) == r::INVALID);
    assert(r::emit(s, b, r::child(a)) == r::INVALID);
    checked("child attachment is single-use and rejects invalid parentage and cycles");
    var eof = r::runtime(); let finished = r::create(eof); assert(r::finish(eof, finished));
    let late_child = r::create(eof, finished); assert(r::accepts(eof, finished) && r::live(eof, late_child));
    r::cancel(eof, finished); assert(r::create(eof, finished).slot < 0);
    checked("finished output keeps parent authority for children until cancellation");
    var other = r::runtime(); var wrong = r::frames(other, Counter {});
    assert(r::output(s, wrong, r::OutputHandle {}, 1, init).slot < 0 && s.count == 2);
    assert(r::emit(other, a, r::text("foreign")) == r::INVALID);
    r::dispose(s); assert(!r::live(s, a) && !r::wake(s, b) && r::emit(s, a, r::text("late")) == r::INVALID);
    checked("foreign frame stores and disposed handles cannot mutate another runtime");
    var cap = r::runtime(r::Config { regions: 2 });
    let c = r::create(cap); let e = r::create(cap, c); assert(r::create(cap, c).slot < 0 && cap.count == 2);
    var invalid = r::runtime(r::Config { regions: 4, items: 2 }); assert(!invalid.active);
    checked("region admission and invalid configurations fail without overflowing storage");
}
fn output_pressure() {
    var s = r::runtime(r::Config { regions: 2, items: 3, bytes: 480, per_region: 4 });
    let parent = r::create(s); let child = r::create(s, parent);
    assert(r::emit(s, child, r::text("one")) == r::OK && r::emit(s, child, r::text("two")) == r::OK);
    assert(r::emit(s, child, r::text("blocked")) == r::BLOCKED && s.items == 2 && s.bytes == 320);
    assert(r::emit(s, parent, r::child(child)) == r::OK && s.items == 3);
    checked("descendant output cannot consume the credit needed to expose its parent reference");
    let n, ok = r::take(s, child); assert(ok && n.size == 3 && s.entries[child.slot].ready);
    assert(r::emit(s, child, r::text("retry")) == r::OK);
    assert(s.peak_items == 3 && s.peak_bytes == 480);
    checked("blocked output retries after consumption and respects global record and byte credits");
    var per = r::runtime(r::Config { regions: 1, items: 4, bytes: 640, per_region: 1 }); let h = r::create(per);
    assert(r::emit(per, h, r::text("first")) == r::OK && r::emit(per, h, r::text("second")) == r::BLOCKED);
    let first, have = r::take(per, h); assert(have && first.bytes[0] == 'f');
    assert(r::emit(per, h, r::text("second")) == r::OK);
    let second, again = r::take(per, h); assert(again && second.bytes[0] == 's');
    checked("per-region bounded FIFO never drops or advances a rejected emission");
    var long: u8[129] = ['x'; 129]; assert(r::emit(per, h, r::text(long)) == r::INVALID);
    assert(per.items == 0 && per.bytes == 0);
    checked("oversized and invalid nodes are rejected atomically");
}
fn fairness() {
    var s = r::runtime(r::Config { regions: 2, items: 2, bytes: 320, per_region: 1 }); var pool = r::frames(s, Counter {});
    let a = r::output(s, pool, r::OutputHandle {}, 2000, init); let b = r::output(s, pool, r::OutputHandle {}, 2000, init);
    assert(r::service(s, pool, 20, produce) <= 4 && pool.values[a.slot].value == 1 && pool.values[b.slot].value == 1);
    let before = s.turns; assert(r::service(s, pool, 100, produce) == 0 && s.turns == before);
    checked("stalled producers park instead of filling or spinning the ready queue");
    for tick in 2000 {
        let na, oka = r::take(s, a); let nb, okb = r::take(s, b); assert(oka && okb);
        r::service(s, pool, 20, produce);
    }
    assert(r::status(s, a) == r::DONE && r::status(s, b) == r::DONE && pool.values[a.slot].value == 2000 && pool.values[b.slot].value == 2000);
    assert(s.items == 0 && s.peak_items == 2 && s.peak_bytes == 320);
    checked("slow consumers bound memory while round-robin producers both finish");
    var ready = r::runtime(); let x = r::create(ready); let y = r::create(ready);
    for i in 100 { r::wake(ready, x); }
    let one, has = r::next_ready(ready); let two, also = r::next_ready(ready); let none, more = r::next_ready(ready);
    assert(has && also && !more && r::same(one, x) && r::same(two, y));
    checked("repeated wakeups coalesce and do not starve another ready producer");
}
fn admission() {
    var s = r::runtime(r::Config { io: 1 }); let a = r::create(s); let b = r::create(s, a);
    let permit = r::acquire(s, a); assert(permit.slot >= 0 && r::acquire(s, b).slot < 0 && s.io_count == 1);
    assert(!r::finish(s, a) && r::live(s, a));
    assert(r::release(s, permit) && !r::release(s, permit) && s.entries[b.slot].ready);
    let next = r::acquire(s, b); assert(next.slot >= 0 && !r::release(s, permit) && s.io_count == 1);
    checked("I/O capacity waits and lease generations reject duplicate or stale releases");
    assert(r::finish(s, a) && r::live(s, b) && s.io_count == 1);
    checked("initial parent completion neither joins nor disposes live child output");
    assert(r::cancel(s, a) && r::status(s, b) == r::CANCELLED && s.io_count == 0 && !r::release(s, next));
    checked("parent teardown invalidates descendants and releases their capacity exactly once");
    var failed = r::runtime(); let f = r::create(failed); let c = r::create(failed, f);
    r::emit(failed, f, r::child(c)); r::emit(failed, c, r::text("discard")); r::fail(failed, f, 42);
    assert(r::status(failed, f) == r::FAILED && failed.entries[f.slot].error == 42 && r::status(failed, c) == r::CANCELLED && failed.items == 0);
    checked("failure is observable and clears queued subtree output without stale publication");
}
fn rendering() {
    var s = r::runtime(); let root = r::create(s); let body = r::create(s, root); let pending = r::create(s, body);
    r::emit(s, root, r::child(body, r::MAIN)); r::finish(s, root);
    r::emit(s, body, r::text("Ready <&>", r::H1)); r::emit(s, body, r::child(pending));
    r::emit(s, body, r::text("Footer", r::FOOTER)); r::finish(s, body);
    var view = v::renderer(s, root, 0, 50); var shell: u8[>..] = [];
    loop { let p, ok = v::next(view, s, 0); if !ok { break; } assert(p.kind == v::HTML); shell.append(p.bytes[..p.size]); }
    assert(eq(shell, "<main><h1>Ready &lt;&amp;&gt;</h1>") && v::deadline(view) == 50);
    checked("ready static structure serializes before pending content with dynamic text escaping");
    let waiting, has_waiting = v::next(view, s, 49); assert(!has_waiting);
    loop { let p, ok = v::next(view, s, 50); if !ok { break; } if p.kind == v::HTML { shell.append(p.bytes[..p.size]); } }
    assert(find(shell, "data-region=") >= 0 && find(shell, "<footer>Footer</footer></main>") >= 0);
    assert(view.shell_done && r::live(s, pending));
    checked("shared render deadline emits a placed slot and continues without cancelling the producer");
    r::emit(s, pending, r::text("Late", r::SECTION)); r::finish(s, pending);
    var begin = false; var end = false; var final = false; var payload: u8[>..] = [];
    loop { let p, ok = v::next(view, s, 60); if !ok { break; } assert(r::same(p.target, pending));
        if p.kind == v::BEGIN_PATCH { begin = true; } if p.kind == v::HTML { payload.append(p.bytes[..p.size]); }
        if p.kind == v::END_PATCH { end = true; } if p.kind == v::FINAL { final = true; assert(p.status == r::DONE); }
    }
    assert(begin && end && final && view.closed && eq(payload, "<section>Late</section>"));
    checked("late output arrives in bounded patch frames addressed to the original slot");
}
fn many_slots() {
    var s = r::runtime(); let root = r::create(s); var children: r::OutputHandle[4] = [r::OutputHandle {}; 4];
    for i in 4 { children[i] = r::create(s, root); r::emit(s, root, r::child(children[i])); }
    r::finish(s, root); var view = v::renderer(s, root, 100, 50);
    let waiting, has_waiting = v::next(view, s, 149); assert(!has_waiting); var slots = 0;
    loop { let p, ok = v::next(view, s, 150); if !ok { break; } if p.kind == v::HTML { slots++; } }
    assert(slots == 4 && view.shell_done);
    checked("multiple pending siblings share one absolute budget rather than restarting a timer");
    for i in 4 { r::finish(s, children[i]); }
    loop { let p, ok = v::next(view, s, 150); if !ok { break; } }
    assert(view.closed);
    checked("empty completed streams remove their anchors and terminate cleanly");
}
fn typed_tasks() {
    var m = d::begin(); d::pump(m);
    var work: q::Work[3] = [q::Work {}; 3];
    for i in 3 { let w, ok = q::take_work(m.io.scope); assert(ok && w.kind == q::START); work[i] = w; }
    let no, more = q::take_work(m.io.scope); assert(!more && m.runtime.io_count == 3);
    checked("profile and order regions dispatch three B003 typed tasks before rendering or completion");
    assert(d::receive(m, work[2].ticket, 200, "25") && r::status(m.runtime, m.orders) == r::DONE && r::status(m.runtime, m.profile) == r::LIVE);
    checked("later sibling progresses independently without a whole-stage barrier");
    d::receive(m, work[1].ticket, 200, "7"); d::receive(m, work[0].ticket, 200, "17");
    assert(r::status(m.runtime, m.profile) == r::DONE && m.runtime.io_count == 0);
    checked("dependent producer resumes only after both independently requested values arrive");
    d::dispose(m); assert(!d::receive(m, work[0].ticket, 200, "999"));
    checked("disposed component task completions are rejected by the shared typed task runtime");

    var tiny = d::begin(0, 0, 1); d::pump(tiny);
    for pass in 3 {
        let w, ok = q::take_work(tiny.io.scope); assert(ok && w.kind == q::START);
        assert(d::receive(tiny, w.ticket, 200, "1"));
    }
    assert(tiny.runtime.peak_io == 1 && tiny.runtime.io_count == 0 && r::status(tiny.runtime, tiny.profile) == r::DONE && r::status(tiny.runtime, tiny.orders) == r::DONE);
    checked("one I/O permit still completes nested producers without capacity deadlock");
    d::dispose(tiny);
    var failure = d::begin(); d::pump(failure); let w, ok = q::take_work(failure.io.scope); assert(ok);
    d::receive(failure, w.ticket, 503, ""); assert(r::status(failure.runtime, failure.profile) == r::FAILED);
    assert(q::read(failure.io.scope, failure.io.numbers, failure.frames.values[failure.profile.slot].tasks[1]).status != q::PENDING);
    assert(r::live(failure.runtime, failure.orders)); d::dispose(failure);
    checked("region failure cancels its own unfinished tasks while independent sibling ownership survives");
}
fn nested_patches() {
    var s = r::runtime(); let root = r::create(s); let late = r::create(s, root); let nested = r::create(s, late);
    r::emit(s, root, r::child(late)); r::finish(s, root); var view = v::renderer(s, root, 0, 0);
    var first: u8[>..] = [];
    loop { let p, ok = v::next(view, s, 0); if !ok { break; } if p.kind == v::HTML { first.append(p.bytes[..p.size]); } }
    assert(find(first, "data-region=") >= 0);
    r::emit(s, late, r::child(nested, r::SECTION)); r::finish(s, late);
    var patch: u8[>..] = []; var completed = false;
    loop { let p, ok = v::next(view, s, 1); if !ok { break; }
        if p.kind == v::HTML { patch.append(p.bytes[..p.size]); }
        if p.kind == v::FINAL && r::same(p.target, late) { completed = true; }
    }
    assert(completed && find(patch, "<section><template data-region=") == 0 && find(patch, "</section>") > 0 && view.deferred[nested.slot]);
    checked("late parent patches can install nested pending slots without waiting for grandchildren");
    r::emit(s, nested, r::text("<script>not executable</script>")); r::finish(s, nested);
    var found = false;
    loop { let p, ok = v::next(view, s, 2); if !ok { break; }
        if p.kind == v::HTML { assert(r::same(p.target, nested)); assert(find(p.bytes[..p.size], "&lt;script&gt;") == 0); found = true; }
    }
    assert(found && view.closed);
    checked("nested stream output targets the inner region and escapes content before placement");

    var failed = r::runtime(); let p = r::create(failed); let c = r::create(failed, p);
    r::emit(failed, p, r::child(c)); r::finish(failed, p); var fv = v::renderer(failed, p, 0, 0);
    loop { let x, ok = v::next(fv, failed, 0); if !ok { break; } }
    r::fail(failed, c, 9); let ending, have = v::next(fv, failed, 1);
    assert(have && ending.kind == v::FINAL && ending.status == r::FAILED && r::same(ending.target, c));
    checked("failed deferred regions terminate with typed status instead of hanging a slot");
    var cap = r::runtime(); let a = r::create(cap); let b = r::create(cap, a);
    r::emit(cap, a, r::child(b)); r::finish(cap, a); var cv = v::renderer(cap, a, 0, 0); cv.max_patch_bytes = 8;
    loop { let x, ok = v::next(cv, cap, 0); if !ok { break; } }
    r::emit(cap, b, r::text("a patch larger than eight bytes")); r::finish(cap, b);
    let begin, has_begin = v::next(cv, cap, 1); let error, has_error = v::next(cv, cap, 1);
    assert(has_begin && begin.kind == v::BEGIN_PATCH && has_error && error.kind == v::ERROR && !cap.active);
    checked("patch assembly has its own byte budget and fails closed instead of growing without limit");
    var once = r::runtime(); let h = r::create(once); var first_view = v::renderer(once, h, 0, 1); var duplicate = v::renderer(once, h, 0, 1);
    assert(!first_view.closed && duplicate.closed && duplicate.error != 0);
    checked("a second renderer cannot attach to and drain an already-owned region stream");
}
fn reuse() {
    var s = r::runtime(r::Config { regions: 3, items: 4, bytes: 640, per_region: 2, io: 1 });
    let root = r::create(s); let old = r::create(s, root); let stale_lease = r::acquire(s, old);
    assert(stale_lease.slot >= 0 && r::emit(s, root, r::child(old)) == r::OK);
    assert(r::cancel(s, old) && r::status(s, old) == r::CANCELLED && !r::reclaim(s, old));
    checked("terminal output cannot recycle while its parent reference is still queued");
    let reference, present = r::take(s, root); assert(present && r::same(reference.child, old));
    assert(r::detach(s, root, old) && r::reclaim(s, old));
    assert(!r::valid(s, old) && !r::wake(s, old) && !r::release(s, stale_lease));
    let fresh = r::create(s, root); assert(fresh.slot == old.slot && fresh.generation > old.generation);
    assert(!r::valid(s, old) && r::emit(s, root, r::child(old)) == r::INVALID);
    let fresh_lease = r::acquire(s, fresh); assert(fresh_lease.slot >= 0 && !r::release(s, stale_lease));
    assert(r::release(s, fresh_lease) && r::live(s, root));
    checked("reused slots reject stale handles and permits while preserving the live parent");
    r::cancel(s, fresh); assert(r::reclaim(s, fresh));
}
fn renderer_reuse() {
    var s = r::runtime(r::Config { regions: 4, items: 4, bytes: 640, per_region: 2 });
    let root = r::create(s); let container = r::create(s, root); let old = r::create(s, container);
    assert(r::emit(s, container, r::child(old)) == r::OK && r::finish(s, container));
    var view = v::renderer(s, container, 0, 0);
    loop { let p, ok = v::next(view, s, 0); if !ok { break; } }
    assert(!r::reclaim(s, old));
    r::cancel(s, old);
    loop { let p, ok = v::next(view, s, 1); if !ok { break; } }
    assert(view.closed && !r::reclaim(s, old));
    assert(r::detach(s, container, old) && r::reclaim(s, old));
    let fresh = r::create(s, root); assert(fresh.slot == old.slot && fresh.generation > old.generation);
    assert(!r::valid(s, old) && !r::wake(s, old) && r::emit(s, old, r::text("stale")) == r::INVALID);
    checked("renderer pins deferred generations until close, then detached reuse rejects stale output");
}
fn reclaim_subtree() {
    var s = r::runtime(r::Config { regions: 3, items: 4, bytes: 640, per_region: 2 });
    let parent = r::create(s); let child = r::create(s, parent);
    assert(r::emit(s, parent, r::child(child)) == r::OK);
    let parent_ref, parent_has_ref = r::take(s, parent); assert(parent_has_ref && parent_ref.kind == r::CHILD);
    assert(r::emit(s, child, r::text("retained")) == r::OK && r::finish(s, child));
    assert(!r::reclaim(s, parent));
    let queued, present = r::take(s, child); assert(present && queued.kind == r::TEXT);
    assert(r::detach(s, parent, child));
    assert(r::reclaim(s, child));
    assert(r::finish(s, parent));
    assert(r::reclaim(s, parent));
    checked("parent reclaim waits for terminal descendants to drain and reclaim");
}
export fn run() -> i64 {
    checks = 0; identity(); output_pressure(); fairness(); admission(); rendering(); many_slots(); typed_tasks(); nested_patches(); reuse(); renderer_reuse(); reclaim_subtree(); return checks;
}
fn main() { run(); }
