import std;
import streams;

var checks: i64 = 0;
fn checked(label: const u8[:]) { checks++; print("PASS ", label); }
fn empty(s: streams::Scope&) { let e, ok = streams::take(s); assert(!ok); }
fn expect(s: streams::Scope&, stream: streams::Stream, a: i64 = 0, b: i64 = 0,
        width: i32 = 1, kind: i32 = streams::NEXT, error: i32 = 0) {
    let e, ok = streams::take(s); assert(ok);
    assert(e.stream.owner == stream.owner && e.stream.slot == stream.slot && e.kind == kind && e.error == error);
    if kind == streams::NEXT { assert(e.value.count == width && e.value.items[0] == a); if width > 1 { assert(e.value.items[1] == b); } }
}
fn joins() {
    var s = streams::scope(); let a = streams::source(s); let b = streams::source(s);
    let latest = streams::combine_latest(s, a, b); let paired = streams::zip(s, a, b, 2);
    assert(streams::listen(s, latest) && streams::listen(s, paired));
    streams::send(s, a, 1); streams::send(s, a, 2); empty(s);
    streams::send(s, b, 10); expect(s, latest, 2, 10, 2); expect(s, paired, 1, 10, 2);
    streams::send(s, b, 20); expect(s, latest, 2, 20, 2); expect(s, paired, 2, 20, 2);
    streams::send(s, b, 20); expect(s, latest, 2, 20, 2); empty(s);
    checked("latest joins and positional zip differ; equal event payloads are preserved");
    streams::close(s, a); expect(s, paired, 0, 0, 1, streams::END);
    streams::close(s, b); expect(s, latest, 0, 0, 1, streams::END); empty(s);
    checked("zip drains completed inputs and latest joins retain completed cached values");
}
fn zip_bounds() {
    var s = streams::scope(); let a = streams::source(s); let b = streams::source(s);
    let pair = streams::zip(s, a, b, 2); let sibling = streams::combine_latest(s, a, b);
    streams::listen(s, pair); streams::listen(s, sibling);
    streams::send(s, a, 1); streams::send(s, a, 2); streams::send(s, a, 3);
    expect(s, pair, 0, 0, 1, streams::ERROR, streams::OVERFLOW);
    streams::send(s, b, 9); expect(s, sibling, 3, 9, 2); empty(s); assert(s.active);
    checked("zip overflow fails its branch without dropping pairs or killing a shared sibling");
    var q = streams::scope(); let x = streams::source(q); let y = streams::source(q); let z = streams::zip(q, x, y, 2); streams::listen(q, z);
    for i in 100 { streams::send(q, x, i); streams::send(q, y, i + 100); expect(q, z, i, i + 100, 2); }
    assert(q.active); checked("bounded zip FIFOs wrap and reuse storage");
}
fn timers() {
    var s = streams::scope(); let input = streams::source(s); let d = streams::debounce(s, input, 300); streams::listen(s, d);
    streams::send(s, input, 1); assert(streams::deadline(s) == 300); streams::advance(s, 100); streams::send(s, input, 2);
    streams::advance(s, 399); empty(s); streams::advance(s, 400); expect(s, d, 2); assert(streams::deadline(s) == -1);
    checked("debounce replaces pending values and respects the exact quiet-window deadline");
    streams::send(s, input, 3); streams::close(s, input); expect(s, d, 3); expect(s, d, 0, 0, 1, streams::END);
    assert(streams::deadline(s) == -1); checked("debounce completion flushes its trailing value and removes its timer");
    var e = streams::scope(); let a = streams::source(e); let b = streams::debounce(e, a, 5); streams::listen(e, b);
    streams::send(e, a, 1); streams::close(e, a, 502); expect(e, b, 0, 0, 1, streams::ERROR, 502); streams::advance(e, 10); empty(e);
    checked("errors discard pending debounce output and propagate exactly once");
    var zero = streams::scope(); let x = streams::source(zero); let z = streams::debounce(zero, x, 0); streams::listen(zero, z);
    streams::send(zero, x, 1); streams::send(zero, x, 2); empty(zero); streams::advance(zero, 0); expect(zero, z, 2);
    checked("zero-delay debounce is queued rather than synchronously emitted");

    var throttled = streams::scope(); let ti = streams::source(throttled); let tr = streams::throttle(throttled, ti, 10); streams::listen(throttled, tr);
    streams::send(throttled, ti, 1); expect(throttled, tr, 1); streams::send(throttled, ti, 2); empty(throttled);
    assert(streams::deadline(throttled) == 10); streams::advance(throttled, 9); empty(throttled); streams::advance(throttled, 10);
    streams::send(throttled, ti, 3); expect(throttled, tr, 3);
    streams::advance(throttled, 20); streams::send(throttled, ti, 3); expect(throttled, tr, 3);
    streams::close(throttled, ti); expect(throttled, tr, 0, 0, 1, streams::END);
    checked("leading throttle preserves equal occurrences in separate windows and closes cleanly");

    var delayed = streams::scope(); let input = streams::source(delayed);
    let held = streams::delay(delayed, input, 20, 2); streams::listen(delayed, held);
    streams::send(delayed, input, 1); streams::send(delayed, input, 2);
    assert(streams::deadline(delayed) == 20); streams::advance(delayed, 19); empty(delayed);
    streams::advance(delayed, 20); expect(delayed, held, 1); expect(delayed, held, 2); empty(delayed);
    checked("delay preserves every event and equal-deadline arrival order");
    streams::send(delayed, input, 3); streams::close(delayed, input); empty(delayed);
    streams::advance(delayed, 420); expect(delayed, held, 3); expect(delayed, held, 0, 0, 1, streams::END);
    checked("delay drains pending values at their deadlines before completion");

    var bounded = streams::scope(); let x = streams::source(bounded); let d = streams::delay(bounded, x, 10, 2);
    let sibling = streams::combine_latest(bounded, x, x); // invalid self-wiring is checked below, not used
    assert(!bounded.active && bounded.error == streams::INVALID);
    var overflow = streams::scope(); let y = streams::source(overflow); let z = streams::source(overflow); let delayed_y = streams::delay(overflow, y, 10, 2); let sibling = streams::combine_latest(overflow, y, z); streams::listen(overflow, delayed_y); streams::listen(overflow, sibling);
    streams::send(overflow, y, 1); streams::send(overflow, y, 2); streams::send(overflow, y, 3);
    expect(overflow, delayed_y, 0, 0, 1, streams::ERROR, streams::OVERFLOW); assert(overflow.active);
    streams::send(overflow, z, 99); expect(overflow, sibling, 3, 99, 2);
    checked("delay capacity errors its branch while preserving scope ownership");
    var failed = streams::scope(); let f = streams::source(failed); let fd = streams::delay(failed, f, 5); streams::listen(failed, fd);
    streams::send(failed, f, 9); streams::close(failed, f, 77); expect(failed, fd, 0, 0, 1, streams::ERROR, 77); streams::advance(failed, 20); empty(failed);
    checked("delay errors discard pending values immediately");
    var at_limit = streams::scope(); at_limit.now = streams::LIMIT; let l = streams::source(at_limit); let ld = streams::delay(at_limit, l, 1); assert(!at_limit.active && at_limit.error == streams::TIME);
    checked("delay rejects timestamp overflow at construction time");
    var late_limit = streams::scope(); let ll = streams::source(late_limit); let lld = streams::delay(late_limit, ll, 2); streams::listen(late_limit, lld); late_limit.now = streams::LIMIT - 1; assert(streams::send(late_limit, ll, 1) && late_limit.active); expect(late_limit, lld, 0, 0, 1, streams::ERROR, streams::TIME);
    checked("delay rejects timestamp overflow when an event is scheduled");
    var zero_delay = streams::scope(); let zi = streams::source(zero_delay); let zd = streams::delay(zero_delay, zi, 0); streams::listen(zero_delay, zd); streams::send(zero_delay, zi, 7); empty(zero_delay); assert(streams::advance(zero_delay, 0)); expect(zero_delay, zd, 7);
    checked("zero-delay delay waits for advance rather than emitting during send");
    var reused = streams::scope(); let ri = streams::source(reused); let rd = streams::delay(reused, ri, 1, 1); streams::listen(reused, rd);
    for i in 16 { streams::send(reused, ri, i); assert(streams::advance(reused, i + 1)); expect(reused, rd, i); }
    checked("delay queue storage reuses after each due event");
    var shaped = streams::scope(); let si = streams::source(shaped, 2); let sd = streams::delay(shaped, si, 3); streams::listen(shaped, sd); streams::push(shaped, si, streams::Value { items: [4, 5, 0, 0], count: 2 }); streams::advance(shaped, 3); expect(shaped, sd, 4, 5, 2);
    checked("delay preserves tuple width and equal payload occurrences");
    var invalid_delay = streams::scope(); let ii = streams::source(invalid_delay); let bad_zero = streams::delay(invalid_delay, ii, 1, 0); assert(!invalid_delay.active && invalid_delay.error == streams::CAPACITY);
    checked("delay rejects capacities outside the bounded range");
    var equal = streams::scope(); let tick = streams::interval(equal, 5, 10); let ei = streams::source(equal); let ed = streams::delay(equal, ei, 5); streams::listen(equal, tick); streams::listen(equal, ed); streams::send(equal, ei, 20); streams::advance(equal, 5); expect(equal, tick, 10); expect(equal, ed, 20);
    checked("equal-time interval and delay timers retain registration order");
    var disposed = streams::scope(); let q = streams::source(disposed); let qd = streams::delay(disposed, q, 4); streams::listen(disposed, qd); streams::send(disposed, q, 5); streams::dispose(disposed); assert(streams::deadline(disposed) == -1 && !streams::advance(disposed, 10));
    checked("delay disposal cancels pending timers and stale delivery");
}
fn sampling() {
    var s = streams::scope(); let values = streams::source(s); let clock = streams::interval(s, 1000);
    let sampled = streams::sample(s, values, clock); let snapshots = streams::with_latest(s, clock, values);
    streams::listen(s, sampled); streams::listen(s, snapshots);
    streams::advance(s, 1000); empty(s);
    streams::send(s, values, 7); streams::send(s, values, 8); streams::advance(s, 2000);
    expect(s, sampled, 8); expect(s, snapshots, 1, 8, 2);
    streams::advance(s, 3000); expect(s, snapshots, 2, 8, 2); empty(s);
    checked("sampling requires fresh input while with-latest snapshots can repeat on every tick");
    assert(!streams::advance(s, 2000) && s.now == 3000);
    checked("clock rejects backward movement without changing state");
    streams::dispose(s); assert(streams::deadline(s) == -1 && !streams::advance(s, 4000));
    checked("scope disposal disarms all timers and rejects further input");
}
fn switching() {
    var s = streams::scope(); let input = streams::source(s); let result = streams::switch_latest(s, input, 17); streams::listen(s, result);
    streams::send(s, input, 1); let first, ok1 = streams::take_work(s); assert(ok1 && first.kind == streams::START && first.operation == 17 && first.input.items[0] == 1);
    streams::send(s, input, 2); let cancel, ok2 = streams::take_work(s); let second, ok3 = streams::take_work(s);
    assert(ok2 && ok3 && cancel.kind == streams::CANCEL && cancel.token.generation == first.token.generation && second.kind == streams::START);
    assert(!streams::complete(s, first.token, streams::scalar(100)));
    assert(streams::complete(s, second.token, streams::scalar(200))); expect(s, result, 200);
    assert(!streams::complete(s, second.token, streams::scalar(201))); empty(s);
    checked("switch-latest cancels replaced operations and rejects stale or duplicate completions");
    streams::send(s, input, 3); let third, ok4 = streams::take_work(s); assert(ok4);
    streams::close(s, input); empty(s); assert(streams::complete(s, third.token, streams::scalar(300)));
    expect(s, result, 300); expect(s, result, 0, 0, 1, streams::END);
    checked("switch-latest waits for its final pending operation after upstream completion");
}
fn cancellation() {
    var s = streams::scope(); let input = streams::source(s); let result = streams::switch_latest(s, input, 1); streams::listen(s, result);
    streams::send(s, input, 1); let first, ok = streams::take_work(s); assert(ok);
    streams::send(s, input, 2); // Intentionally leave the old cancel and the new start undrained.
    streams::dispose(s); let cancel, has = streams::take_work(s);
    assert(has && cancel.kind == streams::CANCEL_SCOPE && cancel.token.owner == s.owner);
    let none, more = streams::take_work(s); assert(!more && !streams::complete(s, first.token, streams::scalar(1)));
    checked("scope-wide cancellation covers already-started superseded work and undrained commands");
    var q = streams::scope(); let a = streams::source(q); let r = streams::switch_latest(q, a, 1); streams::listen(q, r);
    streams::send(q, a, 9); let job, ready = streams::take_work(q); assert(ready);
    streams::close(q, a, 503); expect(q, r, 0, 0, 1, streams::ERROR, 503);
    let aborted, found = streams::take_work(q); assert(found && aborted.kind == streams::CANCEL);
    assert(!streams::complete(q, job.token, streams::scalar(9)));
    checked("upstream errors cancel active async work before accepting any later completion");
    var f = streams::scope(); let x = streams::source(f); let y = streams::switch_latest(f, x, 2); streams::listen(f, y);
    streams::send(f, x, 1); let task, pending = streams::take_work(f); assert(pending);
    assert(streams::complete(f, task.token, streams::scalar(0), 504)); expect(f, y, 0, 0, 1, streams::ERROR, 504);
    checked("async failures propagate through the same terminal event channel");
}
fn completion() {
    var s = streams::scope(); let a = streams::source(s); let b = streams::source(s);
    let c = streams::combine_latest(s, a, b); let w = streams::with_latest(s, a, b);
    streams::listen(s, c); streams::listen(s, w); streams::close(s, b);
    expect(s, c, 0, 0, 1, streams::END); expect(s, w, 0, 0, 1, streams::END); empty(s);
    checked("joins terminate when an empty completed input makes an output impossible");
    var t = streams::scope(); let x = streams::interval(t, 5, 10); let y = streams::interval(t, 5, 20);
    streams::listen(t, x); streams::listen(t, y); streams::advance(t, 10);
    expect(t, x, 10); expect(t, y, 20); expect(t, x, 11); expect(t, y, 21);
    checked("equal-time timers have deterministic registration order and interval catch-up");
}
fn shapes() {
    var s = streams::scope(); let a = streams::source(s); let b = streams::source(s); let c = streams::source(s); let d = streams::source(s);
    let ab = streams::combine_latest(s, a, b); let cd = streams::zip(s, c, d); let all = streams::combine_latest(s, ab, cd); streams::listen(s, all);
    streams::send(s, a, 1); streams::send(s, b, 2); streams::send(s, c, 3); streams::send(s, d, 4);
    let e, ok = streams::take(s); assert(ok && e.value.count == 4 && e.value.items[0] == 1 && e.value.items[1] == 2 && e.value.items[2] == 3 && e.value.items[3] == 4);
    checked("operators compose and carry bounded owned tuple payloads");
    let invalid = streams::combine_latest(s, all, a); assert(!s.active && s.error == streams::CAPACITY);
    checked("tuple shape limits fail explicitly at construction");
    var p = streams::scope(); var q = streams::scope(); let local = streams::source(p); let foreign = streams::source(q);
    assert(!streams::send(p, foreign, 1)); let bad = streams::zip(p, local, foreign); assert(!p.active && q.active);
    checked("scope identity prevents accidental cross-scope wiring and input delivery");
}
fn bounds() {
    var s = streams::scope(); let a = streams::source(s); streams::listen(s, a);
    for i in 256 { assert(streams::send(s, a, i)); }
    assert(!streams::send(s, a, 256) && s.error == streams::OVERFLOW);
    checked("undrained sink queues fail closed instead of growing without bound");
    var work = streams::scope(); let x = streams::source(work); let y = streams::switch_latest(work, x, 1);
    for i in 100 { streams::send(work, x, i); }
    assert(!work.active && work.error == streams::OVERFLOW);
    let cancel, ok = streams::take_work(work); assert(ok && cancel.kind == streams::CANCEL_SCOPE);
    checked("undrained work queues fail closed with a scope cancellation command");
    var many = streams::scope(); for i in 33 { streams::source(many); }
    assert(!many.active && many.error == streams::CAPACITY);
    checked("node allocation has an explicit per-scope capacity");
    var busy = streams::scope(); streams::interval(busy, 1); assert(!streams::advance(busy, 10000) && busy.error == streams::OVERFLOW);
    checked("large timer catch-up has a bounded work budget");
    var overflow = streams::scope(); streams::advance(overflow, streams::LIMIT - 1); streams::interval(overflow, 2);
    assert(!overflow.active && overflow.error == streams::TIME);
    checked("timer deadline arithmetic checks overflow");
}
export fn run() -> i64 {
    checks = 0; joins(); zip_bounds(); timers(); sampling(); switching(); cancellation(); completion(); shapes(); bounds(); return checks;
}
fn main() { let total = run(); print("CHECKS ", total); }
