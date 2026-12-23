// General task metadata and typed owned result stores. No host pointers or closures.
namespace async_tasks;
import std;

// Host-neutral scheduler observation around this scope.  These helpers do not
// own a second queue: native and browser hosts still consume the canonical
// Work queue and task deadlines below.
const IDLE:           i32 = 0;
const WORK_READY:     i32 = 1;
const DEADLINE_READY: i32 = 2;
const CLOSED:         i32 = 3;
const CANCEL_READY:   i32 = 4;
struct Wake { state: i32 = IDLE, deadline: i64 = -1, work: i32 = 0 }
const FREE:        i32 = 0; const PENDING: i32 = 1; const SUCCEEDED: i32 = 2;
const FAILED:      i32 = 3; const CANCELLED: i32 = 4; const TIMED_OUT: i32 = 5;
const APPLICATION: i32 = 1; const TRANSPORT: i32 = 2; const DECODE: i32 = 3;
const DEADLINE:    i32 = 4; const CANCELLATION: i32 = 5; const CAPACITY: i32 = 6;
const INVALID:     i32 = 7; const DISPOSED: i32 = 8;
const START:       i32 = 1; const CANCEL: i32 = 2; const CANCEL_SCOPE: i32 = 3;
// Internal CPU continuation. It is consumed by the host and re-entered on a
// later scheduler turn; it is never an external request.
const CONTINUE:  i32 = 4;
const FAIL_FAST: i32 = 0; const ALL_SETTLED: i32 = 1;
const MAX:       i64 = 0x7fffffffffffffff;
struct Token { owner: i64 = 0, slot: i32 = -1, generation: i64 = 0, store: i32 = 0 }
struct Error { kind: i32 = 0, code: i32 = 0, origin: Token = Token {} }
struct Task<T> { ticket: Token = Token {}, admission: Error = Error {} }
struct Cell<T> { generation: i64 = 0, value: T }
struct Store<T> { owner: i64, id: i32, seed: T, cells: Cell<T>[32] }
struct Outcome<T> { status: i32, error: Error = Error {}, value: T }
const REQUEST_BYTES: i64 = 512;
struct Request { operation: i32 = 0, key: i64 = 0, size: i32 = 0, bytes: u8[512] = [0; 512] }
struct Work { kind: i32 = START, ticket: Token = Token {}, request: Request = Request {} }
struct Options { mode: i32 = FAIL_FAST, cancel_remaining: bool = false, timeout_ms: i64 = -1 }
struct Node {
    state:    i32       = FREE, generation: i64 = 0, store: i32 = 0,
    error:    Error     = Error {}, due: i64 = -1, dispatched: bool = false,
    group:    bool      = false, options: Options = Options {},
    children: Token[16] = [Token {}; 16], count: i32 = 0,
}
struct Scope {
    owner: i64      = 0, active: bool = false, now: i64 = 0, next_store: i32 = 1,
    fatal: Error    = Error {}, nodes: Node[32] = [Node {}; 32],
    work:  Work[64] = [Work {}; 64], head: i32 = 0, count: i32 = 0, continuation: bool = false,
}
struct All<A, B> { ticket: Token, admission: Error = Error {}, first: Task<A>, second: Task<B> }
struct Joined<A, B> { status: i32, error: Error = Error {}, first: Outcome<A>, second: Outcome<B> }
struct Many<T> { ticket: Token, admission: Error = Error {}, tasks: Task<T>[16], count: i32 }
struct Batch<T> { status: i32, error: Error = Error {}, items: Outcome<T>[16], count: i32 }
var next_owner: i64 = 1;
fn identity() -> i64 {
    assert(next_owner < MAX); let owner = next_owner; next_owner++; return owner;
}
fn scope() -> Scope {
    return Scope { owner: identity(), active: true };
}
fn store<T>(s: Scope&, seed: T) -> Store<T> {
    assert(s.active && s.next_store < 0x7fffffff);
    let id = s.next_store; s.next_store++;
    return Store<T> { owner: s.owner, id: id, seed: seed, cells: [Cell<T> { value: seed }; 32] };
}
fn same(a: Token, b: Token) -> bool {
    a.owner == b.owner && a.slot == b.slot && a.generation == b.generation && a.store == b.store
}
fn token(s: const Scope&, slot: i64) -> Token {
    Token { owner: s.owner, slot: slot as i32, generation: s.nodes[slot].generation, store: s.nodes[slot].store }
}
fn valid(s: const Scope&, t: Token) -> bool {
    return t.owner == s.owner && s.owner != 0 && t.slot >= 0 && t.slot < 32 && s.nodes[t.slot].state != FREE &&
        t.generation == s.nodes[t.slot].generation && t.store == s.nodes[t.slot].store;
}
fn accepts(s: const Scope&, t: Token) -> bool {
    return s.active && valid(s, t) && !s.nodes[t.slot].group && s.nodes[t.slot].state == PENDING;
}
fn owns<T>(s: const Scope&, pool: const Store<T>&, t: Token) -> bool {
    s.owner == pool.owner && pool.id == t.store && valid(s, t) && pool.cells[t.slot].generation == t.generation
}
fn halt(s: Scope&, error: Error) {
    if !s.active { return; }
    s.active = false; s.fatal = error;
    for i in 32 {
        if s.nodes[i].state == PENDING {
            s.nodes[i].state = CANCELLED; s.nodes[i].error = Error { kind: CANCELLATION, origin: token(s, i) };
        }
        s.nodes[i].due = -1; s.nodes[i].dispatched = false;
    }
    // Covers superseded operations even if their individual cancel wasn't drained.
    s.continuation = false;
    s.head = 0; s.count = 1; s.work[0] = Work { kind: CANCEL_SCOPE, ticket: Token { owner: s.owner } };
}
fn dispose(s: Scope&) { halt(s, Error {}); }
fn enqueue(s: Scope&, work: Work) -> bool {
    if !s.active { return false; }
    if s.count >= 64 { halt(s, Error { kind: CAPACITY }); return false; }
    s.work[(s.head + s.count) % 64] = work; s.count++; return true;
}
fn continue_later(s: Scope&) -> bool {
    if !s.active || s.continuation { return s.active; }
    if s.count >= 64 { halt(s, Error { kind: CAPACITY }); return false; }
    s.work[(s.head + s.count) % 64] = Work { kind: CONTINUE, ticket: Token { owner: s.owner } };
    s.count++; s.continuation = true; return true;
}
fn allocate(s: Scope&, store: i32) -> Token {
    if !s.active { return Token {}; }
    for i in 32 {
        if s.nodes[i].state == FREE && s.nodes[i].generation < MAX {
            let generation = s.nodes[i].generation + 1;
            s.nodes[i] = Node { state: PENDING, generation: generation, store: store };
            return token(s, i);
        }
    }
    return Token {};
}
fn finish(s: Scope&, t: Token, state: i32, error: Error) {
    if !s.active || !valid(s, t) || s.nodes[t.slot].state != PENDING { return; }
    let cancel = s.nodes[t.slot].dispatched && state != SUCCEEDED;
    s.nodes[t.slot].state = state; s.nodes[t.slot].error = error;
    s.nodes[t.slot].due = -1; s.nodes[t.slot].dispatched = false;
    if cancel { enqueue(s, Work { kind: CANCEL, ticket: t }); }
}
recursive fn cancel_tree(s: Scope&, t: Token, error: Error, depth: i32 = 0) {
    if depth >= 32 || !s.active || !valid(s, t) || s.nodes[t.slot].state != PENDING { return; }
    finish(s, t, CANCELLED, error);
    if s.nodes[t.slot].group && s.nodes[t.slot].options.cancel_remaining {
        for i in s.nodes[t.slot].count { cancel_tree(s, s.nodes[t.slot].children[i], error, depth + 1); }
    }
}
fn settle(s: Scope&) {
    // Joins only reference existing nodes, so this bounded fixed point is acyclic.
    for pass in 32 {
        var changed = false;
        for i in 32 {
            if !s.active { return; }
            if s.nodes[i].state != PENDING || !s.nodes[i].group { continue; }
            var done = true; var failure = Error {}; var failed_state: i32 = FAILED;
            for j in s.nodes[i].count {
                let child = s.nodes[i].children[j];
                if !valid(s, child) { failure = Error { kind: INVALID, origin: child }; continue; }
                let n = s.nodes[child.slot];
                if n.state == PENDING { done = false; }
                else if n.state != SUCCEEDED && failure.kind == 0 { failure = n.error; failed_state = n.state; }
            }
            let fail = failure.kind != 0 && s.nodes[i].options.mode == FAIL_FAST;
            if !fail && !done { continue; }
            let ticket = token(s, i);
            finish(s, ticket, if fail { failed_state } else { SUCCEEDED }, if fail { failure } else { Error {} });
            changed = true;
            if fail && s.nodes[i].options.cancel_remaining {
                for j in s.nodes[i].count {
                    cancel_tree(s, s.nodes[i].children[j], Error { kind: CANCELLATION, origin: ticket });
                }
            }
        }
        if !changed { return; }
    }
}
fn request(operation: i32, bytes: const u8[:], key: i64 = 0) -> Request {
    var r = Request { operation: operation, key: key };
    if bytes.len > REQUEST_BYTES { r.size = -1; return r; }
    r.size = bytes.len as i32;
    for c, i in bytes { r.bytes[i] = c; } return r;
}
fn due(s: const Scope&, timeout_ms: i64) -> i64 {
    if timeout_ms < 0 { return -1; } return s.now + timeout_ms;
}
fn timeout_valid(s: const Scope&, timeout_ms: i64) -> bool { timeout_ms >= -1 && (timeout_ms < 0 || s.now <= MAX - timeout_ms) }
fn start<T>(s: Scope&, pool: Store<T>&, request: Request, timeout_ms: i64 = -1) -> Task<T> {
    if !s.active { return Task<T> { admission: Error { kind: DISPOSED } }; }
    if pool.owner != s.owner || request.size < 0 || request.size > REQUEST_BYTES || !timeout_valid(s, timeout_ms) {
        return Task<T> { admission: Error { kind: INVALID } };
    }
    if s.count >= 64 { return Task<T> { admission: Error { kind: CAPACITY } }; }
    let t = allocate(s, pool.id);
    if t.slot < 0 { return Task<T> { admission: Error { kind: CAPACITY } }; }
    pool.cells[t.slot] = Cell<T> { generation: t.generation, value: pool.seed };
    s.nodes[t.slot].due = due(s, timeout_ms);
    if timeout_ms == 0 { finish(s, t, TIMED_OUT, Error { kind: DEADLINE, origin: t }); }
    else { enqueue(s, Work { ticket: t, request: request }); }
    return Task<T> { ticket: t };
}
// Compiler-owned computations resolve these tasks without dispatching a host operation.
fn deferred<T>(s: Scope&, pool: Store<T>&, timeout_ms: i64 = -1) -> Task<T> {
    if !s.active { return Task<T> { admission: Error { kind: DISPOSED } }; }
    if pool.owner != s.owner || !timeout_valid(s, timeout_ms) { return Task<T> { admission: Error { kind: INVALID } }; }
    let t = allocate(s, pool.id);
    if t.slot < 0 { return Task<T> { admission: Error { kind: CAPACITY } }; }
    pool.cells[t.slot] = Cell<T> { generation: t.generation, value: pool.seed };
    s.nodes[t.slot].due = due(s, timeout_ms);
    if timeout_ms == 0 { finish(s, t, TIMED_OUT, Error { kind: DEADLINE, origin: t }); }
    return Task<T> { ticket: t };
}
fn take_work(s: Scope&) -> Work, bool {
    while s.count > 0 {
        let w = s.work[s.head]; s.head = (s.head + 1) % 64; s.count--;
        if w.kind == CONTINUE { s.continuation = false; return w, true; }
        if w.kind != START { return w, true; }
        if accepts(s, w.ticket) { s.nodes[w.ticket.slot].dispatched = true; return w, true; }
    }
    return Work {}, false;
}
fn resolve<T>(s: Scope&, pool: Store<T>&, t: Token, value: T) -> bool {
    if !accepts(s, t) || !owns(s, pool, t) { return false; }
    pool.cells[t.slot].value = value;
    finish(s, t, SUCCEEDED, Error {}); settle(s); return true;
}
fn reject(s: Scope&, t: Token, error: Error) -> bool {
    if !accepts(s, t) { return false; }
    var failure = error;
    if failure.kind == 0 { failure.kind = APPLICATION; } failure.origin = t;
    finish(s, t, FAILED, failure); settle(s); return true;
}
fn decode<T, Decode>(s: Scope&, pool: Store<T>&, t: Token, body: const u8[:]) -> bool {
    if !accepts(s, t) || !owns(s, pool, t) { return false; }
    let value, ok = Decode(body);
    if !ok { return reject(s, t, Error { kind: DECODE }); }
    return resolve(s, pool, t, value);
}
fn read<T>(s: const Scope&, pool: const Store<T>&, task: Task<T>) -> Outcome<T> {
    if task.admission.kind != 0 { return Outcome<T> { status: FAILED, error: task.admission, value: pool.seed }; }
    if !s.active {
        return Outcome<T> { status: if s.fatal.kind != 0 { FAILED } else { CANCELLED }, error: if s.fatal.kind != 0 { s.fatal } else { Error { kind: DISPOSED } }, value: pool.seed };
    }
    if !owns(s, pool, task.ticket) { return Outcome<T> { status: FAILED, error: Error { kind: INVALID }, value: pool.seed }; }
    let n = s.nodes[task.ticket.slot];
    return Outcome<T> { status: n.state, error: n.error, value: if n.state == SUCCEEDED { pool.cells[task.ticket.slot].value } else { pool.seed } };
}
fn join(s: Scope&, children: const Token[:], options: Options = Options {}) -> Token, Error {
    if !s.active { return Token {}, Error { kind: DISPOSED }; }
    if children.len > 16 || !timeout_valid(s, options.timeout_ms) || (options.mode != FAIL_FAST && options.mode != ALL_SETTLED) { return Token {}, Error { kind: INVALID }; }
    for t in children { if !valid(s, t) { return Token {}, Error { kind: INVALID }; } }
    let t = allocate(s, 0); if t.slot < 0 { return t, Error { kind: CAPACITY }; }
    s.nodes[t.slot].group = true; s.nodes[t.slot].options = options;
    s.nodes[t.slot].due = due(s, options.timeout_ms); s.nodes[t.slot].count = children.len as i32;
    for child, i in children { s.nodes[t.slot].children[i] = child; }
    if options.timeout_ms == 0 {
        finish(s, t, TIMED_OUT, Error { kind: DEADLINE, origin: t });
        if options.cancel_remaining { for child in children { cancel_tree(s, child, Error { kind: CANCELLATION, origin: t }); } }
    }
    settle(s); return t, Error {};
}
fn all<A, B>(s: Scope&, a: Task<A>, b: Task<B>, options: Options = Options {}) -> All<A, B> {
    if a.admission.kind != 0 || b.admission.kind != 0 {
        return All<A, B> { ticket: Token {}, admission: if a.admission.kind != 0 { a.admission } else { b.admission }, first: a, second: b };
    }
    let t, failure = join(s, [a.ticket, b.ticket], options);
    return All<A, B> { ticket: t, admission: failure, first: a, second: b };
}
fn all_many<T>(s: Scope&, tasks: const Task<T>[:], options: Options = Options {}) -> Many<T> {
    var ids: Token[16] = [Token {}; 16]; var copies: Task<T>[16] = [Task<T> {}; 16];
    if tasks.len > 16 { return Many<T> { ticket: Token {}, admission: Error { kind: INVALID }, tasks: copies, count: 0 }; }
    var admission = Error {};
    for task, i in tasks { ids[i] = task.ticket; copies[i] = task; if admission.kind == 0 && task.admission.kind != 0 { admission = task.admission; } }
    if admission.kind != 0 { return Many<T> { ticket: Token {}, admission: admission, tasks: copies, count: tasks.len as i32 }; }
    let t, failure = join(s, ids[..tasks.len], options);
    return Many<T> { ticket: t, admission: failure, tasks: copies, count: tasks.len as i32 };
}
fn state(s: const Scope&, t: Token) -> i32 {
    if !s.active { return if s.fatal.kind != 0 { FAILED } else { CANCELLED }; }
    return if valid(s, t) { s.nodes[t.slot].state } else { FAILED };
}
fn error(s: const Scope&, t: Token, admission: Error = Error {}) -> Error {
    if admission.kind != 0 { return admission; }
    if !s.active { return if s.fatal.kind != 0 { s.fatal } else { Error { kind: DISPOSED } }; }
    return if valid(s, t) { s.nodes[t.slot].error } else { Error { kind: INVALID } };
}
fn read<A, B>(s: const Scope&, a: const Store<A>&, b: const Store<B>&, group: All<A, B>) -> Joined<A, B> {
    let first = read(s, a, group.first); let second = read(s, b, group.second);
    let wrong = first.error.kind == INVALID || second.error.kind == INVALID;
    return Joined<A, B> { status: if wrong { FAILED } else { state(s, group.ticket) }, error: if wrong { Error { kind: INVALID } } else { error(s, group.ticket, group.admission) }, first: first, second: second };
}
fn read<T>(s: const Scope&, pool: const Store<T>&, group: Many<T>) -> Batch<T> {
    var out = Batch<T> { status: state(s, group.ticket), error: error(s, group.ticket, group.admission), items: [Outcome<T> { status: FREE, value: pool.seed }; 16], count: group.count };
    for i in group.count {
        out.items[i] = read(s, pool, group.tasks[i]);
        if out.items[i].error.kind == INVALID { out.status = FAILED; out.error = Error { kind: INVALID }; }
    }
    return out;
}
fn cancel(s: Scope&, t: Token) -> bool {
    if !s.active || !valid(s, t) || s.nodes[t.slot].state != PENDING { return false; }
    cancel_tree(s, t, Error { kind: CANCELLATION, origin: t }); settle(s); return true;
}
fn cancel<T>(s: Scope&, task: Task<T>) -> bool { cancel(s, task.ticket) }
fn cancel<A, B>(s: Scope&, group: All<A, B>) -> bool { cancel(s, group.ticket) }
fn cancel<T>(s: Scope&, group: Many<T>) -> bool { cancel(s, group.ticket) }
fn referenced(s: const Scope&, t: Token) -> bool {
    for n in s.nodes { if n.state != FREE && n.group { for i in n.count { if same(n.children[i], t) { return true; } } } }
    return false;
}
fn release(s: Scope&, t: Token) -> bool {
    if !s.active || !valid(s, t) || s.nodes[t.slot].state == PENDING || referenced(s, t) { return false; }
    let generation = s.nodes[t.slot].generation; s.nodes[t.slot] = Node { generation: generation }; return true;
}
fn release<T>(s: Scope&, pool: Store<T>&, task: Task<T>) -> bool {
    if !owns(s, pool, task.ticket) || !release(s, task.ticket) { return false; }
    pool.cells[task.ticket.slot] = Cell<T> { value: pool.seed }; return true;
}
fn release<A, B>(s: Scope&, group: All<A, B>) -> bool { release(s, group.ticket) }
fn release<T>(s: Scope&, group: Many<T>) -> bool { release(s, group.ticket) }
fn deadline(s: const Scope&) -> i64 {
    if !s.active { return -1; } var result: i64 = -1;
    for n in s.nodes { if n.state == PENDING && n.due >= 0 && (result < 0 || n.due < result) { result = n.due; } }
    return result;
}
fn advance(s: Scope&, now: i64) -> bool {
    if !s.active || now < s.now { return false; }
    loop {
        let next = deadline(s); if next < 0 || next > now { break; } s.now = next;
        for i in 32 {
            if s.nodes[i].state != PENDING || s.nodes[i].due != next { continue; }
            let t = token(s, i); finish(s, t, TIMED_OUT, Error { kind: DEADLINE, origin: t });
            if s.nodes[i].group && s.nodes[i].options.cancel_remaining {
                for j in s.nodes[i].count { cancel_tree(s, s.nodes[i].children[j], Error { kind: CANCELLATION, origin: t }); }
            }
        }
        settle(s); if !s.active { return false; }
    }
    s.now = now; return true;
}

fn observe(s: const Scope&) -> Wake {
    if !s.active { return Wake { state: if s.count > 0 { CANCEL_READY } else { CLOSED }, work: s.count }; }
    let due = deadline(s);
    return Wake { state: if s.count > 0 { WORK_READY } else if due >= 0 { DEADLINE_READY } else { IDLE }, deadline: due, work: s.count };
}
