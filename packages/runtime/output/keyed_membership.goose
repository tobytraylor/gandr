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
fn duplicate_scoped(keys: const i64[:], parents: const i32[:]) -> bool {
    for i in keys.len { for j in i { if keys[i] == keys[j] && parents[i] == parents[j] { return true; } } }
    return false;
}
fn find<T>(rows: const Row<T>[32], count: i32, key: i64) -> i32 {
    var found: i32 = -1; var matches: i32 = 0;
    for i in count { if rows[i].active && rows[i].key == key { found = i; matches++; } }
    if matches == 1 { return found; }
    return -1;
}
fn find_scoped<T>(rows: const Row<T>[32], count: i32, key: i64, registry: const owners::Registry&, parent: cs::Handle) -> i32 {
    let parent_slot = parent.slot; var found: i32 = -1; var matches: i32 = 0;
    for i in count {
        if !rows[i].active || rows[i].key != key { continue; }
        let actual_parent = registry.tree.nodes[rows[i].child.slot].parent;
        if actual_parent == parent_slot { found = i; matches++; }
    }
    if matches == 1 { return found; }
    return -1;
}
// Flat preparation remains a small, stable frame for the original profile.
fn prepare<T>(old: const State<T>&, candidate: State<T>&, keys: const i64[:], requests: const q::Request[:]) -> bool {
    if !old.scope.active || old.pool.owner != old.scope.owner || !owners::accepts(old.registry, old.scope, owners::root(old.registry)) || !r::accepts(old.output, old.root) || keys.len > MAX_ROWS || duplicate(keys) { return false; }
    // The legacy flat path must never silently detach a nested row from its
    // parent. Callers with parent-qualified rows must use commit_nested.
    for i in old.count {
        if old.rows[i].active && old.registry.tree.nodes[old.rows[i].child.slot].parent != 0 { return false; }
    }
    for i in old.count {
        let row = old.rows[i]; var retained = false; for key in keys { if key == row.key { retained = true; } }
        if !retained && row.active {
            if owners::accepts(candidate.registry, candidate.scope, row.child) && !owners::retire(candidate.registry, candidate.scope, row.child) { return false; }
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
        let task = owners::start(candidate.registry, candidate.scope, candidate.pool, child, requests[index]);
        if task.admission.kind != 0 { return false; }
        candidate.rows[index] = Row<T> { key: key, child: child, output: output, task: task, active: true };
    }
    candidate.count = keys.len as i32; candidate.revision++; return true;
}

fn prepare_nested<T>(old: const State<T>&, candidate: State<T>&, keys: const i64[:], requests: const q::Request[:], parents: const i32[:]) -> bool {
    if !old.scope.active || old.pool.owner != old.scope.owner || !owners::accepts(old.registry, old.scope, owners::root(old.registry)) || !r::accepts(old.output, old.root) ||
        keys.len > MAX_ROWS || (parents.len == 0 && duplicate(keys)) || (parents.len != 0 && (parents.len != keys.len || duplicate_scoped(keys, parents))) { return false; }
    // Parent indices form a topological order.  A parent must be present in
    // the same candidate and precede its child, which makes the preflight
    // deterministic and avoids partially constructing a cycle.
    if parents.len != 0 {
        for i in parents.len {
            if parents[i] >= i || parents[i] < -1 { return false; }
        }
    }
    // Resolve retention against the old topology before retiring anything.
    // A child whose candidate parent is new must also be new; matching by key
    // alone would orphan the old child and leak its task/output authority.
    var old_matches: i32[32] = [0; 32];
    for i in MAX_ROWS { old_matches[i] = -1; }
    for index in keys.len {
        let parent_index = if parents.len == 0 { -1 } else { parents[index] };
        if parent_index >= 0 && old_matches[parent_index] < 0 { continue; }
        let parent = if parent_index >= 0 { old.rows[old_matches[parent_index]].child } else { owners::root(old.registry) };
        let matched = if parents.len == 0 { find(old.rows, old.count, keys[index]) } else { find_scoped(old.rows, old.count, keys[index], old.registry, parent) };
        old_matches[index] = matched;
    }
    // Revoke removed rows in the private candidate. Cancellation only queues
    // internal work; it does not dispatch host effects during preparation.
    for i in old.count {
        let row = old.rows[i]; var retained = false;
        for index in keys.len { if old_matches[index] == i { retained = true; break; } }
        if !retained && row.active {
            // Retiring a parent revokes its descendants in one subtree walk;
            // descendants encountered later in this loop are already stale.
            if owners::accepts(candidate.registry, candidate.scope, row.child) {
                if !owners::retire(candidate.registry, candidate.scope, row.child) { return false; }
            }
            let state = r::status(candidate.output, row.output);
            if (state == r::LIVE || state == r::DONE) && !r::cancel(candidate.output, row.output) { return false; }
            if state == r::NONE { return false; }
            if candidate.retired_count >= MAX_ROWS { return false; }
            candidate.retired[candidate.retired_count] = row; candidate.retired_count++;
        }
    }
    if !candidate.scope.active || candidate.revision >= q::MAX - 1 { return false; }
    for key, index in keys {
        let parent_index = if parents.len == 0 { -1 } else { parents[index] };
        var parent_child = cs::Handle { tree: 0, slot: 0, generation: 0 };
        var parent_output = r::OutputHandle {};
        if parent_index >= 0 {
            if parent_index >= index || !candidate.rows[parent_index].active { return false; }
            parent_child = candidate.rows[parent_index].child;
            parent_output = candidate.rows[parent_index].output;
            if !owners::accepts(candidate.registry, candidate.scope, parent_child) || !r::accepts(candidate.output, parent_output) { return false; }
        }
        let old_row = old_matches[index];
        if old_row >= 0 {
            let retained = old.rows[old_row];
            if !owners::accepts(old.registry, old.scope, retained.child) || !r::accepts(old.output, retained.output) { return false; }
            // Reparenting a live row would mutate ownership without a
            // renderer transaction.  Require the caller to retire/remount it.
            let wanted_parent_slot = if parent_index >= 0 { parent_child.slot } else { 0 };
            if candidate.registry.tree.nodes[retained.child.slot].parent != wanted_parent_slot { return false; }
            candidate.rows[index] = retained; continue;
        }
        let child = owners::mount(candidate.registry, candidate.scope, key, parent_child);
        if child.slot < 1 { return false; }
        let output = r::create(candidate.output, if parent_index >= 0 { parent_output } else { candidate.root });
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
// Nested keyed membership uses row indices as explicit parent references.
// Index -1 means the registry/output root; otherwise the parent must appear
// earlier in the same key vector.  This is an internal transaction seam only.
fn commit_nested<T>(m: Membership<T>&, expected_revision: i64, keys: const i64[:], parents: const i32[:], requests: const q::Request[:]) -> bool {
    if m.live.revision != expected_revision || keys.len != requests.len || parents.len != keys.len { return false; }
    m.scratch = m.live;
    if !prepare_nested(m.live, m.scratch, keys, requests, parents) { m.scratch = m.live; return false; }
    m.live = m.scratch; return true;
}
fn unqualified(parent: cs::Handle) -> bool { return parent.tree == 0 && parent.slot == -1 && parent.generation == 0; }
fn active<T>(m: const Membership<T>&, key: i64, parent: cs::Handle = cs::Handle {}) -> bool {
    if !m.live.scope.active || m.live.pool.owner != m.live.scope.owner || !r::accepts(m.live.output, m.live.root) { return false; }
    let i = if unqualified(parent) { find(m.live.rows, m.live.count, key) } else {
        if !owners::accepts(m.live.registry, m.live.scope, parent) { return false; }
        find_scoped(m.live.rows, m.live.count, key, m.live.registry, parent)
    };
    if i < 0 { return false; }
    return owners::accepts(m.live.registry, m.live.scope, m.live.rows[i].child) && r::accepts(m.live.output, m.live.rows[i].output);
}
fn retired_count<T>(m: const Membership<T>&) -> i32 { return m.live.retired_count; }
// Reaping is deliberately separate from commit: hosts must drain cancellation
// work and acknowledge output detachment before reclaimed slots can return.
fn reap<T>(m: Membership<T>&) -> i32 {
    if !m.live.scope.active || m.live.scope.count != 0 || m.live.retired_count == 0 { return 0; }
    m.scratch = m.live;
    // Output parents cannot be reclaimed before their descendants. Reap in
    // bounded bottom-up passes, retaining blocked entries in scratch so one
    // reader pin or join makes the entire operation fail atomically.
    var reclaimed_outputs: i32 = 0;
    var reclaimed_mask:    u64 = 0;
    for pass in MAX_ROWS {
        var progressed = false;
        for i in m.scratch.retired_count {
            if (reclaimed_mask & ((1 as u64) << i)) != 0 { continue; }
            let old = m.scratch.retired[i]; var has_retired_child = false;
            for j in m.scratch.retired_count {
                if (reclaimed_mask & ((1 as u64) << j)) != 0 { continue; }
                let child = m.scratch.retired[j].output;
                if child.slot >= 0 && child.slot < m.scratch.output.count &&
                    m.scratch.output.entries[child.slot].parent.slot == old.output.slot &&
                    m.scratch.output.entries[child.slot].parent.generation == old.output.generation { has_retired_child = true; }
            }
            if has_retired_child { continue; }
            if r::status(m.scratch.output, old.output) == r::NONE {
                reclaimed_mask |= (1 as u64) << i; reclaimed_outputs++; progressed = true; continue;
            }
            if r::reclaim(m.scratch.output, old.output) {
                reclaimed_mask |= (1 as u64) << i; reclaimed_outputs++; progressed = true;
            }
        }
        if reclaimed_outputs == m.scratch.retired_count { break; }
        if !progressed { break; }
    }
    if reclaimed_outputs != m.scratch.retired_count { m.scratch = m.live; return 0; }
    let reclaimed = owners::reclaim(m.scratch.registry, m.scratch.scope);
    if reclaimed != m.scratch.retired_count { m.scratch = m.live; return 0; }
    m.scratch.retired = [Row<T> {}; 32]; m.scratch.retired_count = 0; m.live = m.scratch; return reclaimed;
}
fn row<T>(m: const Membership<T>&, key: i64, parent: cs::Handle = cs::Handle {}) -> Row<T> {
    if !active(m, key, parent) { return Row<T> {}; }
    let i = if unqualified(parent) { find(m.live.rows, m.live.count, key) } else { find_scoped(m.live.rows, m.live.count, key, m.live.registry, parent) };
    if i < 0 { return Row<T> {}; }
    return m.live.rows[i];
}
// Resolve only through a captured row authority. Key lookup alone is unsafe:
// a removed key may already have been reused with a new child/task generation.
fn complete<T>(m: Membership<T>&, authority: const Row<T>&, value: T) -> bool {
    if !authority.active || !m.live.scope.active || m.live.pool.owner != m.live.scope.owner ||
        !owners::accepts(m.live.registry, m.live.scope, authority.child) ||
        !r::accepts(m.live.output, m.live.root) || !r::accepts(m.live.output, authority.output) { return false; }
    var index: i32 = -1;
    for i in m.live.count {
        if m.live.rows[i].active && m.live.rows[i].key == authority.key && m.live.rows[i].child == authority.child { index = i; }
    }
    if index < 0 { return false; }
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
