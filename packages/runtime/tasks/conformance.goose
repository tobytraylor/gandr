import std;
import async_tasks;
namespace q = async_tasks;
struct Record { number: i64 = 0, label: u8[8] = [0; 8], size: i32 = 0 }
var checks: i64 = 0;
fn checked(name: const u8[:]) { checks++; print("PASS ", name); }
fn parallel() {
    var s = q::scope(); var records = q::store(s, Record {}); var numbers = q::store(s, 0 as i64);
    let a = q::start(s, records, q::request(1, "/a")); let b = q::start(s, numbers, q::request(1, "/b")); let group = q::all(s, a, b);
    let wa, oka = q::take_work(s); let wb, okb = q::take_work(s);
    assert(oka && okb && wa.kind == q::START && wb.kind == q::START && q::same(wa.ticket, a.ticket) && q::same(wb.ticket, b.ticket));
    assert(q::read(s, records, numbers, group).status == q::PENDING);
    checked("independent typed tasks dispatch together before either completion");
    assert(q::resolve(s, numbers, b.ticket, 25)); assert(q::read(s, records, numbers, group).status == q::PENDING);
    var value = Record { number: 17, label: ['o', 'k', 0, 0, 0, 0, 0, 0], size: 2 };
    assert(q::resolve(s, records, a.ticket, value)); value.label[0] = 'x';
    let result = q::read(s, records, numbers, group);
    assert(result.status == q::SUCCEEDED && result.first.value.number == 17 && result.first.value.label[0] == 'o' && result.second.value == 25);
    q::dispose(s); assert(result.first.value.label[0] == 'o' && result.second.value == 25);
    checked("heterogeneous results join in declaration order and remain owned copies");
}
fn failure_modes() {
    var s = q::scope(); var pool = q::store(s, 0 as i64);
    let a = q::start(s, pool, q::request(1, "a")); let b = q::start(s, pool, q::request(1, "b"));
    let fast = q::all(s, a, b); let collect = q::all(s, a, b, q::Options { mode: q::ALL_SETTLED });
    assert(q::reject(s, a.ticket, q::Error { kind: q::APPLICATION, code: 42 }));
    assert(q::read(s, pool, pool, fast).status == q::FAILED && q::read(s, pool, pool, fast).error.code == 42);
    assert(q::read(s, pool, pool, collect).status == q::PENDING && q::read(s, pool, b).status == q::PENDING);
    checked("fail-fast rejects promptly without implicit sibling cancellation");
    q::resolve(s, pool, b.ticket, 9); let result = q::read(s, pool, pool, collect);
    assert(result.status == q::SUCCEEDED && result.first.status == q::FAILED && result.second.status == q::SUCCEEDED && result.second.value == 9);
    checked("collect-all preserves separate typed success and error outcomes");

    var owned = q::scope(); var values = q::store(owned, 0 as i64);
    let x = q::start(owned, values, q::request(1, "x")); let y = q::start(owned, values, q::request(1, "y"));
    let pair = q::all(owned, x, y, q::Options { cancel_remaining: true });
    let wx, okx = q::take_work(owned); let wy, oky = q::take_work(owned); assert(okx && oky);
    q::reject(owned, x.ticket, q::Error { kind: q::TRANSPORT, code: 503 });
    assert(!q::accepts(owned, y.ticket) && !q::resolve(owned, values, y.ticket, 4));
    assert(q::read(owned, values, y).status == q::CANCELLED && q::read(owned, values, values, pair).status == q::FAILED);
    var saw_cancel = false;
    loop { let w, ok = q::take_work(owned); if !ok { break; } if w.kind == q::CANCEL && q::same(w.ticket, y.ticket) { saw_cancel = true; } }
    assert(saw_cancel);
    checked("optional sibling cancellation invalidates work before the host cancellation command");
}
fn deadlines() {
    var s = q::scope(); var pool = q::store(s, 0 as i64); assert(q::advance(s, 100));
    let task = q::start(s, pool, q::request(1, "a"), 50); let w, ok = q::take_work(s); assert(ok && q::deadline(s) == 150);
    q::advance(s, 149); assert(q::read(s, pool, task).status == q::PENDING);
    q::advance(s, 150); assert(q::read(s, pool, task).status == q::TIMED_OUT && q::read(s, pool, task).error.kind == q::DEADLINE);
    assert(!q::resolve(s, pool, task.ticket, 1)); let cancel, has = q::take_work(s); assert(has && cancel.kind == q::CANCEL);
    assert(!q::advance(s, 149) && s.now == 150);
    checked("absolute deadlines win at equality and reject late completion and backward clocks");
    let zero = q::start(s, pool, q::request(1, "zero"), 0); assert(q::read(s, pool, zero).status == q::TIMED_OUT);
    let none, more = q::take_work(s); assert(!more);
    checked("zero-duration tasks time out before host work starts");

    var group_scope = q::scope(); var values = q::store(group_scope, 0 as i64);
    let a = q::start(group_scope, values, q::request(1, "a"), 100); let b = q::start(group_scope, values, q::request(1, "b"), 200);
    let group = q::all(group_scope, a, b, q::Options { cancel_remaining: true, timeout_ms: 10 });
    q::advance(group_scope, 300);
    assert(q::read(group_scope, values, values, group).status == q::TIMED_OUT);
    assert(q::read(group_scope, values, a).status == q::CANCELLED && q::read(group_scope, values, b).status == q::CANCELLED && q::deadline(group_scope) == -1);
    checked("join deadlines cancel pending children when requested and precede later leaf deadlines");
}
fn cancellation() {
    var s = q::scope(); var pool = q::store(s, 0 as i64); let a = q::start(s, pool, q::request(1, "a"));
    assert(q::cancel(s, a)); let none, has = q::take_work(s); assert(!has && !q::cancel(s, a));
    checked("cancelling undelivered work suppresses its start without issuing a fake host cancel");
    let b = q::start(s, pool, q::request(1, "b")); let work, ok = q::take_work(s); assert(ok);
    q::cancel(s, b); let cancel, found = q::take_work(s); assert(found && cancel.kind == q::CANCEL && q::same(cancel.ticket, b.ticket));
    assert(!q::resolve(s, pool, b.ticket, 9));
    checked("cancelling active work delivers an exact opaque token and rejects later success");

    let c = q::start(s, pool, q::request(1, "c")); let d = q::start(s, pool, q::request(1, "d")); let group = q::all(s, c, d);
    q::cancel(s, group); assert(q::read(s, pool, c).status == q::PENDING && q::read(s, pool, pool, group).status == q::CANCELLED);
    checked("cancelling a nonowning join does not cancel shared children");
    let issued, ready = q::take_work(s); assert(ready); q::cancel(s, c); q::dispose(s);
    let scope_cancel, have = q::take_work(s); assert(have && scope_cancel.kind == q::CANCEL_SCOPE && scope_cancel.ticket.owner == s.owner);
    assert(!q::resolve(s, pool, issued.ticket, 10)); q::dispose(s); let no, again = q::take_work(s); assert(!again);
    checked("scope teardown cancels issued and superseded work once and invalidates every completion");
}
fn many() {
    var s = q::scope(); var pool = q::store(s, 0 as i64); var tasks: q::Task<i64>[5] = [q::Task<i64> {}; 5];
    for i in 5 { tasks[i] = q::start(s, pool, q::request(1, "number", i)); }
    let group = q::all_many(s, tasks);
    for i in 5 { let j = 4 - i; q::resolve(s, pool, tasks[j].ticket, j * 10); }
    let result = q::read(s, pool, group); assert(result.status == q::SUCCEEDED && result.count == 5);
    for i in 5 { assert(result.items[i].status == q::SUCCEEDED && result.items[i].value == i * 10); }
    checked("arbitrary homogeneous batches preserve input order under reversed completions");
    let value = q::start(s, pool, q::request(1, "equal")); q::resolve(s, pool, value.ticket, 0);
    assert(q::read(s, pool, value).status == q::SUCCEEDED);
    checked("successful completion is observable even when its value equals the initial seed");
    let empty = q::all_many(s, tasks[..0]); assert(q::read(s, pool, empty).status == q::SUCCEEDED && q::read(s, pool, empty).count == 0);
    checked("an empty all batch succeeds immediately without dispatching work");
    let twice = q::all(s, value, value); assert(q::read(s, pool, pool, twice).status == q::SUCCEEDED);
    checked("the same task can appear multiple times without duplicate execution");
}
fn decode_record(body: const u8[:]) -> Record, bool {
    let n, ok = parse_int(body); return Record { number: n, label: ['v', 0, 0, 0, 0, 0, 0, 0], size: 1 }, ok;
}
fn storage() {
    var s = q::scope(); var records = q::store(s, Record {}); var others = q::store(s, Record {});
    let a = q::start(s, records, q::request(1, "record"));
    assert(!q::resolve(s, others, a.ticket, Record { number: 99 }));
    assert(q::decode(s, records, a.ticket, "17", decode_record));
    assert(q::read(s, records, a).value.number == 17 && q::read(s, others, a).error.kind == q::INVALID);
    checked("typed stores enforce runtime store identity and decode into owned records");
    let invalid = q::start(s, records, q::request(1, "invalid")); assert(q::decode(s, records, invalid.ticket, "bad", decode_record));
    assert(q::read(s, records, invalid).status == q::FAILED && q::read(s, records, invalid).error.kind == q::DECODE && q::read(s, records, invalid).value.number == 0);
    checked("decoder failure cannot publish a partial typed result");
    assert(!q::resolve(s, records, a.ticket, Record { number: 50 }));
    var foreign = q::scope(); var foreign_pool = q::store(foreign, Record {});
    assert(!q::resolve(foreign, foreign_pool, a.ticket, Record {}));
    checked("duplicate and foreign-scope completions cannot overwrite results");

    let b = q::start(s, records, q::request(1, "b")); let group = q::all(s, a, b); q::resolve(s, records, b.ticket, Record { number: 2 });
    assert(q::read(s, others, records, group).status == q::FAILED && q::read(s, others, records, group).error.kind == q::INVALID);
    checked("wrong same-type stores cannot turn a joined outcome into a false success");
    assert(!q::release(s, records, a)); assert(q::release(s, group)); assert(q::release(s, records, a));
    let newer = q::start(s, records, q::request(1, "new"));
    assert(newer.ticket.slot == a.ticket.slot && newer.ticket.generation != a.ticket.generation);
    assert(!q::resolve(s, records, a.ticket, Record { number: 100 }) && q::read(s, records, a).error.kind == q::INVALID);
    q::resolve(s, records, newer.ticket, Record { number: 3 }); assert(q::read(s, records, newer).value.number == 3);
    checked("joins pin result lifetimes and released slots reject obsolete generations on reuse");
}
fn limits() {
    var s = q::scope(); var pool = q::store(s, 0 as i64); var bytes: u8[513] = [0; 513];
    let invalid = q::start(s, pool, q::request(1, bytes)); assert(invalid.admission.kind == q::INVALID && s.active);
    var full_bytes: u8[512] = [120; 512]; let full_request = q::request(1, full_bytes); full_bytes[511] = 0;
    assert(full_request.size == 512 && full_request.bytes[511] == 120);
    var path: u8[2] = ['o', 'k']; let copied = q::start(s, pool, q::request(1, path)); path[0] = 'x';
    let work, ok = q::take_work(s); assert(ok && work.request.bytes[0] == 'o');
    checked("request payloads are bounded owned copies and bad admission leaves the scope usable");
    for i in 31 { q::start(s, pool, q::request(1, "capacity")); }
    let full = q::start(s, pool, q::request(1, "full")); assert(full.admission.kind == q::CAPACITY && s.active);
    let group = q::all(s, copied, copied); assert(group.admission.kind == q::CAPACITY);
    checked("task and join capacity exhaustion reports admission errors without corrupting existing tasks");

    var pressure = q::scope(); var values = q::store(pressure, 0 as i64);
    for i in 100 {
        if !pressure.active { break; }
        let task = q::start(pressure, values, q::request(1, "reuse"));
        let issued, has = q::take_work(pressure); // First drain may be an old cancellation.
        if has && issued.kind != q::START { loop { let next, more = q::take_work(pressure); if !more || next.kind == q::START { break; } } }
        q::cancel(pressure, task); q::release(pressure, values, task);
    }
    // Repeated cooperative draining remains bounded; individual release is reusable.
    assert(pressure.active); checked("repeated task allocation and release reuse bounded storage");
    var full_queue = q::scope(); var recycled = q::store(full_queue, 0 as i64);
    let active = q::start(full_queue, recycled, q::request(1, "active")); let issued, has = q::take_work(full_queue); assert(has);
    for i in 63 {
        let task = q::start(full_queue, recycled, q::request(1, "cached"));
        q::resolve(full_queue, recycled, task.ticket, i); assert(q::release(full_queue, recycled, task));
    }
    let pending = q::start(full_queue, recycled, q::request(1, "pending")); assert(pending.admission.kind == 0);
    q::cancel(full_queue, active);
    assert(!full_queue.active && full_queue.fatal.kind == q::CAPACITY);
    let all_cancel, ok = q::take_work(full_queue); assert(ok && all_cancel.kind == q::CANCEL_SCOPE);
    checked("command overflow fails closed with cancellation for every potentially issued operation");
    var exhausted = q::scope(); var slots = q::store(exhausted, 0 as i64);
    for i in 32 { exhausted.nodes[i].generation = q::MAX; }
    let no_wrap = q::start(exhausted, slots, q::request(1, "never wrap")); assert(no_wrap.admission.kind == q::CAPACITY);
    checked("exhausted task generations never wrap into old identities");
}
export fn run() -> i64 { checks = 0; parallel(); failure_modes(); deadlines(); cancellation(); many(); storage(); limits(); return checks; }
fn main() { let total = run(); print("CHECKS ", total); }
