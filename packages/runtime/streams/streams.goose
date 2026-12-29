// Bounded event streams. All operator state and scheduling live in Goose.
namespace streams;
import std;

const NEXT:         i32 = 1; const END: i32 = 2; const ERROR: i32 = 3;
const START:        i32 = 1; const CANCEL: i32 = 2;
const CANCEL_SCOPE: i32 = 3;
const CAPACITY:     i32 = 1; const INVALID: i32 = 2; const OVERFLOW: i32 = 3;
const TIME:         i32 = 4; const SHAPE: i32 = 5;
const SOURCE:       i32 = 1; const INTERVAL: i32 = 2; const DEBOUNCE: i32 = 3;
const SAMPLE:       i32 = 4; const WITH_LATEST: i32 = 5; const COMBINE: i32 = 6;
const ZIP:          i32 = 7; const SWITCH: i32 = 8; const DELAY: i32 = 9; const THROTTLE: i32 = 10;
const LIMIT:        i64 = 0x7fffffffffffffff;

// Current prototype payloads are owned tuples of up to four i64s, not pointers.
struct Value { items: i64[4] = [0; 4], count: i32 = 1 }
fn scalar(n: i64) -> Value { Value { items: [n, 0, 0, 0] } }
struct Stream { owner: i64 = 0, slot: i32 = -1 }
struct Token { owner: i64 = 0, slot: i32 = -1, generation: i64 = 0 }
struct Event { stream: Stream = Stream {}, kind: i32 = NEXT, value: Value = Value {}, error: i32 = 0 }
// A subscription is an independently cancellable sink. The provider graph is
// still owned by Scope; removing one sink never stops sibling sinks.
struct Subscription { owner: i64 = 0, slot: i32 = -1, generation: i64 = 0 }
struct SubscriptionSlot {
    stream: Stream   = Stream {}, generation: i64 = 1, active: bool = false,
    queue:  Event[8] = [Event {}; 8], head: i32 = 0, count: i32 = 0, error: i32 = 0,
}
struct Work { kind: i32 = START, token: Token = Token {}, operation: i32 = 0, input: Value = Value {} }
struct Queue { data: Value[8] = [Value {}; 8], head: i32 = 0, count: i32 = 0 }
struct DelayQueue { data: Value[8] = [Value {}; 8], due: i64[8] = [-1; 8], head: i32 = 0, count: i32 = 0 }
struct Node {
    kind:    i32        = SOURCE, width: i32 = 1, a: i32 = -1, b: i32 = -1,
    state:   i32        = NEXT, watched: bool = false,
    first:   Value      = Value {}, second: Value = Value {}, ready_a: bool = false, ready_b: bool = false,
    ended_a: bool       = false, ended_b: bool = false, fresh: bool = false,
    qa:      Queue      = Queue {}, qb: Queue = Queue {}, capacity: i32 = 8,
    delayed: DelayQueue = DelayQueue {},
    due:     i64        = -1, period: i64 = 0, tick: i64 = 0,
    pending: bool       = false, generation: i64 = 0, operation: i32 = 0,
}
struct Scope {
    owner:         i64                   = 0, active: bool = true, error: i32 = 0, now: i64 = 0,
    nodes:         Node[32]              = [Node {}; 32], count: i32 = 0,
    events:        Event[256]            = [Event {}; 256], event_head: i32 = 0, event_count: i32 = 0,
    output:        Event[256]            = [Event {}; 256], output_head: i32 = 0, output_count: i32 = 0,
    work:          Work[128]             = [Work {}; 128], work_head: i32 = 0, work_count: i32 = 0,
    subscriptions: SubscriptionSlot[>..] = [],
}
var next_owner: i64 = 1;
fn init(s: Scope&) {
    // Initialization is a one-time provider operation. Reinitializing a live
    // scope would silently discard queued work, operators, and subscriptions.
    assert(s.owner == 0);
    assert(next_owner < LIMIT);
    let owner = next_owner; next_owner++;
    s.owner = owner; s.active = true; s.error = 0; s.now = 0;
    s.count = 0; s.event_head = 0; s.event_count = 0; s.output_head = 0; s.output_count = 0;
    s.work_head = 0; s.work_count = 0;
    s.subscriptions = [];
}
fn scope() -> Scope {
    var s = Scope {};
    init(s); return s;
}
fn handle(s: const Scope&, slot: i32) -> Stream { Stream { owner: s.owner, slot: slot } }
fn valid(s: const Scope&, stream: Stream) -> bool {
    s.owner != 0 && stream.owner == s.owner && stream.slot >= 0 && stream.slot < s.count
}
fn accepts_subscription(s: const Scope&, sub: Subscription) -> bool {
    if !s.active || sub.owner != s.owner || sub.slot < 0 || sub.slot >= s.subscriptions.len { return false; }
    let sink: const SubscriptionSlot& = s.subscriptions[sub.slot];
    return sink.active && sink.generation == sub.generation && valid(s, sink.stream);
}
fn subscribe(s: Scope&, input: Stream) -> Subscription {
    if !s.active || !valid(s, input) || s.nodes[input.slot].state != NEXT { return Subscription {}; }
    for i in s.subscriptions.len {
        let sink: SubscriptionSlot& = s.subscriptions[i];
        if !sink.active {
            if sink.generation >= LIMIT { continue; }
            sink.generation++;
            sink.stream = input; sink.active = true; sink.head = 0; sink.count = 0; sink.error = 0;
            return Subscription { owner: s.owner, slot: i as i32, generation: sink.generation };
        }
    }
    if s.subscriptions.len >= 32 { return Subscription {}; }
    s.subscriptions.append([SubscriptionSlot {}]);
    let sink: SubscriptionSlot& = s.subscriptions[s.subscriptions.len - 1];
    sink.stream = input; sink.active = true; sink.head = 0; sink.count = 0; sink.error = 0;
    return Subscription { owner: s.owner, slot: (s.subscriptions.len - 1) as i32, generation: sink.generation };
}
fn unsubscribe(s: Scope&, sub: Subscription) -> bool {
    if !accepts_subscription(s, sub) { return false; }
    let sink: SubscriptionSlot& = s.subscriptions[sub.slot];
    sink.active = false; sink.head = 0; sink.count = 0; sink.stream = Stream {};
    return true;
}
fn take_subscription(s: Scope&, sub: Subscription) -> Event, bool {
    if !accepts_subscription(s, sub) { return Event {}, false; }
    let sink: SubscriptionSlot& = s.subscriptions[sub.slot];
    if sink.count == 0 { return Event {}, false; }
    let event = sink.queue[sink.head]; sink.head = (sink.head + 1) % 8; sink.count--; return event, true;
}
fn subscription_error(s: const Scope&, sub: Subscription) -> i32 {
    if sub.owner != s.owner || sub.slot < 0 || sub.slot >= s.subscriptions.len || s.subscriptions[sub.slot].generation != sub.generation { return INVALID; }
    return s.subscriptions[sub.slot].error;
}
fn token(s: const Scope&, slot: i32) -> Token {
    Token { owner: s.owner, slot: slot, generation: s.nodes[slot].generation }
}
fn accepts(s: const Scope&, t: Token) -> bool {
    if !s.active || t.owner != s.owner || t.slot < 0 || t.slot >= s.count { return false; }
    let n: const Node& = s.nodes[t.slot];
    return n.kind == SWITCH && n.state == NEXT && n.pending && n.generation == t.generation;
}
fn stop(s: Scope&, error: i32) {
    // A scope-wide cancel also covers superseded work whose cancel wasn't drained.
    s.work_head = 0; s.work_count = 0;
    s.work[0] = Work { kind: CANCEL_SCOPE, token: Token { owner: s.owner } }; s.work_count = 1;
    for i in s.count {
        s.nodes[i].pending = false; s.nodes[i].due = -1;
    }
    s.active = false; s.error = error; s.event_count = 0; s.output_count = 0;
    for i in s.subscriptions.len { s.subscriptions[i].active = false; s.subscriptions[i].head = 0; s.subscriptions[i].count = 0; }
}
fn dispose(s: Scope&) { if s.active { stop(s, 0); } }
fn command(s: Scope&, w: Work) {
    if !s.active { return; }
    if s.work_count >= 128 { stop(s, OVERFLOW); return; }
    s.work[(s.work_head + s.work_count) % 128] = w; s.work_count++;
}
fn take_work(s: Scope&) -> Work, bool {
    while s.work_count > 0 {
        let w = s.work[s.work_head]; s.work_head = (s.work_head + 1) % 128; s.work_count--;
        if w.kind != START || accepts(s, w.token) { return w, true; }
    }
    return Work {}, false;
}
fn enqueue(s: Scope&, id: i32, kind: i32, value: Value = Value {}, error: i32 = 0) {
    if !s.active { return; }
    if s.event_count >= 256 { stop(s, OVERFLOW); return; }
    s.events[(s.event_head + s.event_count) % 256] = Event { stream: handle(s, id), kind: kind, value: value, error: error };
    s.event_count++;
}
fn terminal(s: Scope&, id: i32, kind: i32, error: i32 = 0) {
    if !s.active || s.nodes[id].state != NEXT { return; }
    if s.nodes[id].pending {
        command(s, Work { kind: CANCEL, token: token(s, id), operation: s.nodes[id].operation });
    }
    if kind == ERROR && s.nodes[id].kind == DELAY {
        s.nodes[id].delayed.head = 0; s.nodes[id].delayed.count = 0;
        s.nodes[id].due = -1;
    }
    s.nodes[id].pending = false;
    if kind != END || s.nodes[id].kind != DELAY || s.nodes[id].delayed.count == 0 { s.nodes[id].due = -1; }
    s.nodes[id].state = kind;
    enqueue(s, id, kind, Value {}, error);
}
fn joined(a: Value, b: Value) -> Value {
    var out = Value { count: a.count + b.count };
    for i in a.count { out.items[i] = a.items[i]; }
    for i in b.count { out.items[a.count + i] = b.items[i]; }
    return out;
}
fn qpush(q: Queue&, v: Value) { q.data[(q.head + q.count) % 8] = v; q.count++; }
fn qpop(q: Queue&) -> Value { let v = q.data[q.head]; q.head = (q.head + 1) % 8; q.count--; return v; }
fn consume(s: Scope&, id: i32, e: Event) {
    if !s.active || s.nodes[id].state != NEXT { return; }
    let left = e.stream.slot == s.nodes[id].a;
    let n: Node& = s.nodes[id];
    if e.kind == ERROR { terminal(s, id, ERROR, e.error); return; }
    if e.kind == END {
        if left { n.ended_a = true; } else { n.ended_b = true; }
        if n.kind == DELAY {
            n.ended_a = true;
            if n.delayed.count == 0 { terminal(s, id, END); }
        } else if n.kind == DEBOUNCE {
            if n.fresh { enqueue(s, id, NEXT, n.first); n.fresh = false; }
            terminal(s, id, END);
        } else if n.kind == SAMPLE { terminal(s, id, END); }
        else if n.kind == THROTTLE { terminal(s, id, END); }
        else if n.kind == WITH_LATEST {
            if left || !n.ready_b { terminal(s, id, END); }
        } else if n.kind == COMBINE {
            if (left && !n.ready_a) || (!left && !n.ready_b) || (n.ended_a && n.ended_b) { terminal(s, id, END); }
        } else if n.kind == ZIP {
            if (n.ended_a && n.qa.count == 0) || (n.ended_b && n.qb.count == 0) { terminal(s, id, END); }
        } else if n.kind == SWITCH && !n.pending { terminal(s, id, END); }
        return;
    }
    if n.kind == DELAY {
        if n.delayed.count >= n.capacity { terminal(s, id, ERROR, OVERFLOW); return; }
        if n.period > LIMIT - s.now { terminal(s, id, ERROR, TIME); return; }
        let index = (n.delayed.head + n.delayed.count) % 8;
        n.delayed.data[index] = e.value; n.delayed.due[index] = s.now + n.period; n.delayed.count++;
        n.due = n.delayed.due[n.delayed.head];
    } else if n.kind == DEBOUNCE {
        if s.now > LIMIT - n.period { terminal(s, id, ERROR, TIME); return; }
        n.first = e.value; n.fresh = true; n.due = s.now + n.period;
    } else if n.kind == THROTTLE {
        // Leading-edge throttle: preserve the first occurrence in each
        // window and drop later occurrences until the due time.
        if n.due < 0 { enqueue(s, id, NEXT, e.value); if s.now > LIMIT - n.period { terminal(s, id, ERROR, TIME); } else { n.due = s.now + n.period; } }
    } else if n.kind == SAMPLE {
        if left { n.first = e.value; n.fresh = true; }
        else if n.fresh { enqueue(s, id, NEXT, n.first); n.fresh = false; }
    } else if n.kind == WITH_LATEST {
        if !left { n.second = e.value; n.ready_b = true; }
        else if n.ready_b { enqueue(s, id, NEXT, joined(e.value, n.second)); }
    } else if n.kind == COMBINE {
        if left { n.first = e.value; n.ready_a = true; } else { n.second = e.value; n.ready_b = true; }
        if n.ready_a && n.ready_b { enqueue(s, id, NEXT, joined(n.first, n.second)); }
    } else if n.kind == ZIP {
        if (left && n.qa.count >= n.capacity) || (!left && n.qb.count >= n.capacity) { terminal(s, id, ERROR, OVERFLOW); return; }
        if left { qpush(n.qa, e.value); } else { qpush(n.qb, e.value); }
        while n.qa.count > 0 && n.qb.count > 0 {
            let a = qpop(n.qa); let b = qpop(n.qb); enqueue(s, id, NEXT, joined(a, b));
        }
        if (n.ended_a && n.qa.count == 0) || (n.ended_b && n.qb.count == 0) { terminal(s, id, END); }
    } else if n.kind == SWITCH {
        if n.generation == LIMIT { terminal(s, id, ERROR, CAPACITY); return; }
        if n.pending { command(s, Work { kind: CANCEL, token: token(s, id), operation: n.operation }); }
        n.generation++; n.pending = true;
        command(s, Work { token: token(s, id), operation: n.operation, input: e.value });
    }
}
fn flush(s: Scope&) {
    var steps: i32 = 0;
    while s.active && s.event_count > 0 {
        if steps >= 8192 { stop(s, OVERFLOW); return; } steps++;
        let e = s.events[s.event_head]; s.event_head = (s.event_head + 1) % 256; s.event_count--;
        if s.nodes[e.stream.slot].watched {
            if s.output_count >= 256 { stop(s, OVERFLOW); return; }
            s.output[(s.output_head + s.output_count) % 256] = e; s.output_count++;
        }
        for i in s.subscriptions.len {
            let sink: SubscriptionSlot& = s.subscriptions[i];
            if !sink.active || sink.stream.slot != e.stream.slot { continue; }
            if sink.count >= 8 {
                sink.active = false; sink.head = 0; sink.count = 0; sink.error = OVERFLOW;
                continue;
            }
            sink.queue[(sink.head + sink.count) % 8] = e; sink.count++;
        }
        for i in s.count {
            if s.nodes[i].a == e.stream.slot || s.nodes[i].b == e.stream.slot { consume(s, i, e); }
        }
    }
}
fn add(s: Scope&, n: Node) -> Stream {
    if !s.active { return Stream {}; }
    if s.count >= 32 { stop(s, CAPACITY); return Stream {}; }
    let id = s.count; s.nodes[id] = n; s.count++; return handle(s, id);
}
fn source(s: Scope&, width: i32 = 1) -> Stream {
    if width < 1 || width > 4 { stop(s, SHAPE); return Stream {}; }
    return add(s, Node { width: width });
}
fn interval(s: Scope&, period: i64, first: i64 = 0) -> Stream {
    if period <= 0 || s.now > LIMIT - period { stop(s, TIME); return Stream {}; }
    return add(s, Node { kind: INTERVAL, due: s.now + period, period: period, tick: first });
}
fn unary(s: Scope&, input: Stream, kind: i32, period: i64 = 0, operation: i32 = 0, width: i32 = 1) -> Stream {
    if !valid(s, input) || s.nodes[input.slot].state != NEXT { stop(s, INVALID); return Stream {}; }
    if period < 0 || width < 1 || width > 4 { stop(s, INVALID); return Stream {}; }
    return add(s, Node { kind: kind, width: if kind == SWITCH { width } else { s.nodes[input.slot].width },
         a: input.slot, period: period, operation: operation });
}
fn debounce(s: Scope&, input: Stream, milliseconds: i64) -> Stream { unary(s, input, DEBOUNCE, milliseconds) }
fn throttle(s: Scope&, input: Stream, milliseconds: i64) -> Stream { unary(s, input, THROTTLE, milliseconds) }
fn delay(s: Scope&, input: Stream, milliseconds: i64, capacity: i32 = 8) -> Stream {
    if capacity < 1 || capacity > 8 { stop(s, CAPACITY); return Stream {}; }
    if milliseconds < 0 { stop(s, INVALID); return Stream {}; }
    if s.now > LIMIT - milliseconds { stop(s, TIME); return Stream {}; }
    let result = unary(s, input, DELAY, milliseconds);
    if s.active && valid(s, result) { s.nodes[result.slot].capacity = capacity; }
    return result;
}
fn switch_latest(s: Scope&, input: Stream, operation: i32, width: i32 = 1) -> Stream { unary(s, input, SWITCH, 0, operation, width) }
fn binary(s: Scope&, a: Stream, b: Stream, kind: i32, capacity: i32 = 8) -> Stream {
    if !valid(s, a) || !valid(s, b) || a.slot == b.slot || s.nodes[a.slot].state != NEXT || s.nodes[b.slot].state != NEXT {
        stop(s, INVALID); return Stream {};
    }
    let width = if kind == SAMPLE { s.nodes[a.slot].width } else { s.nodes[a.slot].width + s.nodes[b.slot].width };
    if width > 4 || capacity < 1 || capacity > 8 { stop(s, CAPACITY); return Stream {}; }
    return add(s, Node { kind: kind, width: width, a: a.slot, b: b.slot, capacity: capacity });
}
fn sample(s: Scope&, values: Stream, ticks: Stream) -> Stream { binary(s, values, ticks, SAMPLE) }
fn with_latest(s: Scope&, trigger: Stream, values: Stream) -> Stream { binary(s, trigger, values, WITH_LATEST) }
fn combine_latest(s: Scope&, a: Stream, b: Stream) -> Stream { binary(s, a, b, COMBINE) }
fn zip(s: Scope&, a: Stream, b: Stream, capacity: i32 = 8) -> Stream { binary(s, a, b, ZIP, capacity) }
fn listen(s: Scope&, input: Stream) -> bool {
    if !s.active || !valid(s, input) { return false; } s.nodes[input.slot].watched = true; return true;
}
fn take(s: Scope&) -> Event, bool {
    if s.output_count == 0 { return Event {}, false; }
    let e = s.output[s.output_head]; s.output_head = (s.output_head + 1) % 256; s.output_count--; return e, true;
}
fn push(s: Scope&, input: Stream, v: Value) -> bool {
    if !s.active || !valid(s, input) || s.nodes[input.slot].kind != SOURCE || s.nodes[input.slot].state != NEXT { return false; }
    if v.count != s.nodes[input.slot].width { return false; }
    enqueue(s, input.slot, NEXT, v); flush(s); return s.active;
}
fn send(s: Scope&, input: Stream, n: i64) -> bool { push(s, input, scalar(n)) }
fn close(s: Scope&, input: Stream, error: i32 = 0) -> bool {
    if !s.active || !valid(s, input) || s.nodes[input.slot].state != NEXT || (s.nodes[input.slot].kind != SOURCE && s.nodes[input.slot].kind != INTERVAL) { return false; }
    terminal(s, input.slot, if error == 0 { END } else { ERROR }, error); flush(s); return s.active;
}
fn complete(s: Scope&, t: Token, value: Value, error: i32 = 0) -> bool {
    if !accepts(s, t) { return false; }
    s.nodes[t.slot].pending = false;
    if error != 0 { terminal(s, t.slot, ERROR, error); }
    else if value.count != s.nodes[t.slot].width { terminal(s, t.slot, ERROR, SHAPE); }
    else {
        enqueue(s, t.slot, NEXT, value);
        if s.nodes[t.slot].ended_a { terminal(s, t.slot, END); }
    }
    flush(s); return true;
}
fn deadline(s: const Scope&) -> i64 {
    if !s.active { return -1; }
    var due: i64 = -1;
    for i in s.count { let d = s.nodes[i].due; if d >= 0 && (due < 0 || d < due) { due = d; } }
    return due;
}
fn advance(s: Scope&, until: i64) -> bool {
    if !s.active || until < s.now { return false; }
    var steps: i32 = 0;
    loop {
        let due = deadline(s); if due < 0 || due > until { break; }
        if steps >= 8192 { stop(s, OVERFLOW); return false; } steps++;
        s.now = due;
        // Equal-time timers fire in registration order; drain each before the next.
        for i in s.count {
            if s.nodes[i].due != due { continue; }
            if s.nodes[i].kind == INTERVAL {
                let value = s.nodes[i].tick;
                enqueue(s, i, NEXT, scalar(value));
                if value == LIMIT || due > LIMIT - s.nodes[i].period { terminal(s, i, ERROR, TIME); }
                else { s.nodes[i].tick++; s.nodes[i].due = due + s.nodes[i].period; }
            } else {
                s.nodes[i].due = -1;
                if s.nodes[i].kind == DELAY {
                    let n: Node& = s.nodes[i];
                    while n.delayed.count > 0 && n.delayed.due[n.delayed.head] <= due {
                        let index = n.delayed.head; enqueue(s, i, NEXT, n.delayed.data[index]);
                        n.delayed.due[index] = -1; n.delayed.head = (n.delayed.head + 1) % 8; n.delayed.count--;
                        if !s.active { return false; }
                    }
                    if n.delayed.count > 0 { n.due = n.delayed.due[n.delayed.head]; }
                    else if n.ended_a { terminal(s, i, END); }
                } else if s.nodes[i].fresh { enqueue(s, i, NEXT, s.nodes[i].first); s.nodes[i].fresh = false; }
            }
            flush(s); if !s.active { return false; }
        }
    }
    s.now = until; return true;
}
