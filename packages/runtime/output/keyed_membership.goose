// Renderer-neutral bounded keyed membership.  This is an internal transaction
// seam for future keyed GSX ownership; it does not add authoring syntax.
namespace keyed_membership;
import std;
import regions;
import async_tasks from "../tasks";
import async_tasks.component_owners;
import async_tasks.component_scopes;
namespace r = regions;
namespace q = async_tasks;
namespace owners = component_owners;
namespace cs = component_scopes;

const MAX_ROWS: i32 = 32;
struct Row<T> {
    key:    i64             = 0,
    child:  cs::Handle      = cs::Handle {},
    output: r::OutputHandle = r::OutputHandle {},
    task:   q::Task<T>      = q::Task<T> {}, active: bool = false,
}
struct State<T> {
    scope:  q::Scope, pool: q::Store<T>, registry: owners::Registry,
    output: r::Runtime, root: r::OutputHandle,
    rows:   Row<T>[32] = [Row<T> {}; 32], retired: Row<T>[32] = [Row<T> {}; 32],
    count:  i32        = 0, retired_count: i32 = 0, revision: i64 = 1,
}
struct Membership<T> { live: State<T>, scratch: State<T> }
fn empty<T>(seed: T) -> Membership<T> {
    let blank = State<T> { scope: q::Scope {}, pool: q::Store<T> { owner: 0, id: 0, seed: seed, cells: [q::Cell<T> { value: seed }; 32] }, registry: owners::Registry {}, output: r::Runtime {}, root: r::OutputHandle {} };
    return Membership<T> { live: blank, scratch: blank };
}
fn init_state<T>(s: State<T>&, seed: T, capacity: i32) {
    s.scope = q::scope(); s.pool = q::store(s.scope, seed); s.registry = owners::registry(s.scope, capacity);
    s.output = r::runtime(r::Config { regions: capacity + 1, items: (capacity + 1) * 2, bytes: (capacity + 1) * 320, per_region: 2, io: capacity });
    s.root = r::create(s.output);
}
fn init<T>(m: Membership<T>&, seed: T, capacity: i32 = 8) -> bool {
    if m.live.scope.owner != 0 || capacity < 1 || capacity >= 32 { return false; }
    init_state(m.live, seed, capacity); m.scratch = m.live; return true;
}
fn duplicate(keys: const i64[:]) -> bool {
    for i in keys.len { for j in i { if keys[i] == keys[j] { return true; } } }
    return false;
}
fn find<T>(rows: const Row<T>[32], count: i32, key: i64) -> i32 {
    for i in count { if rows[i].active && rows[i].key == key { return i; } }
    return -1;
}
fn prepare<T>(old: const State<T>&, candidate: State<T>&, keys: const i64[:], requests: const q::Request[:]) -> bool {
    if !old.scope.active || old.pool.owner != old.scope.owner || !owners::accepts(old.registry, old.scope, owners::root(old.registry)) || !r::accepts(old.output, old.root) ||
        keys.len > MAX_ROWS || duplicate(keys) { return false; }
    // Revoke removed rows in the private candidate. Cancellation only queues
    // internal work; it does not dispatch host effects during preparation.
    for i in old.count {
        let row = old.rows[i];
        var retained = false; for key in keys { if key == row.key { retained = true; } }
        if !retained && row.active {
            if !owners::retire(candidate.registry, candidate.scope, row.child) { return false; }
            let state = r::status(candidate.output, row.output);
            if (state == r::LIVE || state == r::DONE) && !r::cancel(candidate.output, row.output) { return false; }
            if state == r::NONE { return false; }
            if candidate.retired_count >= MAX_ROWS { return false; }
            candidate.retired[candidate.retired_count] = row; candidate.retired_count++;
        }
    }
    if !candidate.scope.active || candidate.revision >= q::MAX - 1 { return false; }
    for key, index in keys {
        let old_row = find(old.rows, old.count, key);
        if old_row >= 0 {
            let retained = old.rows[old_row];
            if !owners::accepts(old.registry, old.scope, retained.child) || !r::accepts(old.output, retained.output) { return false; }
            candidate.rows[index] = retained; continue;
        }
        let child = owners::mount(candidate.registry, candidate.scope, key);
        if child.slot < 1 { return false; }
        let output = r::create(candidate.output, candidate.root);
        if output.slot < 0 { return false; }
        // The caller owns the application protocol.  This transaction only
        // aligns an immutable request with its desired membership key.
        let task = owners::start(candidate.registry, candidate.scope, candidate.pool, child, requests[index]);
        if task.admission.kind != 0 { return false; }
        candidate.rows[index] = Row<T> { key: key, child: child, output: output, task: task, active: true };
    }
    candidate.count = keys.len as i32; candidate.revision++;
    return true;
}
// The caller owns one event loop. Preparation is synchronous and dispatches
// no host callbacks; the revision guard runs before touching transaction scratch.
fn commit<T>(m: Membership<T>&, expected_revision: i64, keys: const i64[:], requests: const q::Request[:]) -> bool {
    if m.live.revision != expected_revision || keys.len != requests.len { return false; }
    m.scratch = m.live;
    if !prepare(m.live, m.scratch, keys, requests) { m.scratch = m.live; return false; }
    m.live = m.scratch; return true;
}
fn active<T>(m: const Membership<T>&, key: i64) -> bool {
    let i = find(m.live.rows, m.live.count, key); if i < 0 { return false; }
    return m.live.scope.active && owners::accepts(m.live.registry, m.live.scope, m.live.rows[i].child) &&
        m.live.pool.owner == m.live.scope.owner && r::accepts(m.live.output, m.live.root) && r::accepts(m.live.output, m.live.rows[i].output);
}
fn retired_count<T>(m: const Membership<T>&) -> i32 { return m.live.retired_count; }
// Reaping is deliberately separate from commit: hosts must drain cancellation
// work and acknowledge output detachment before reclaimed slots can return.
fn reap<T>(m: Membership<T>&) -> i32 {
    if !m.live.scope.active || m.live.scope.count != 0 || m.live.retired_count == 0 { return 0; }
    m.scratch = m.live;
    for i in m.scratch.retired_count {
        let old = m.scratch.retired[i];
        if !r::reclaim(m.scratch.output, old.output) { m.scratch = m.live; return 0; }
    }
    let reclaimed = owners::reclaim(m.scratch.registry, m.scratch.scope);
    if reclaimed != m.scratch.retired_count { m.scratch = m.live; return 0; }
    m.scratch.retired = [Row<T> {}; 32]; m.scratch.retired_count = 0; m.live = m.scratch; return reclaimed;
}
fn row<T>(m: const Membership<T>&, key: i64) -> Row<T> {
    let i = find(m.live.rows, m.live.count, key); if i < 0 || !active(m, key) { return Row<T> {}; } return m.live.rows[i];
}
// Resolve only through a captured row authority. Key lookup alone is unsafe:
// a removed key may already have been reused with a new child/task generation.
fn complete<T>(m: Membership<T>&, authority: const Row<T>&, value: T) -> bool {
    if !authority.active || !active(m, authority.key) { return false; }
    let index = find(m.live.rows, m.live.count, authority.key); if index < 0 { return false; }
    let current = m.live.rows[index];
    if !current.active || current.key != authority.key || current.child != authority.child ||
        !r::same(current.output, authority.output) || !q::same(current.task.ticket, authority.task.ticket) { return false; }
    if !owners::accepts(m.live.registry, m.live.scope, authority.child) || !q::accepts(m.live.scope, authority.task.ticket) { return false; }
    return q::resolve(m.live.scope, m.live.pool, authority.task.ticket, value);
}
fn dispose<T>(m: Membership<T>&) {
    if !m.live.scope.active { return; }
    let root = owners::root(m.live.registry); owners::retire(m.live.registry, m.live.scope, root);
    q::dispose(m.live.scope); r::dispose(m.live.output); m.scratch = m.live;
}
