// Bounded internal component/task ownership. Host work and typed results stay
// in the canonical async_tasks scope; this module owns only lifetime metadata.
namespace component_owners;
import std;
import async_tasks;
import component_scopes;

const MAX_CHILDREN: i32 = 32;
struct Binding {
    child:  component_scopes::Handle = component_scopes::Handle {},
    ticket: async_tasks::Token       = async_tasks::Token {},
}
struct StreamBinding {
    child:  component_scopes::Handle = component_scopes::Handle {},
    owner:  i64                      = 0, slot: i32 = -1, generation: i64 = 0,
    active: bool                     = false,
}
struct Registry {
    scope_owner: i64                    = 0, capacity: i32 = 0, closed: bool = false,
    tree:        component_scopes::Tree = component_scopes::Tree {},
    keys:        i64[32]                = [0; 32], retiring: u64 = 0,
    // Indexed by canonical task slot, not component slot. One child may own
    // several tasks without copying the canonical queue or result stores.
    bindings:        Binding[32]       = [Binding {}; 32],
    stream_bindings: StreamBinding[32] = [StreamBinding {}; 32],
}
fn bound(r: const Registry&, s: const async_tasks::Scope&) -> bool {
    r.scope_owner > 0 && r.scope_owner == s.owner && r.capacity >= 1 &&
        r.capacity <= MAX_CHILDREN && r.tree.identity > 0 && r.tree.count == r.capacity + 1
}
fn same_child(a: component_scopes::Handle, b: component_scopes::Handle) -> bool {
    a.tree == b.tree && a.slot == b.slot && a.generation == b.generation
}
fn registry(s: const async_tasks::Scope&, capacity: i32 = 8) -> Registry {
    if !s.active || s.owner <= 0 || capacity < 1 || capacity > MAX_CHILDREN { return Registry {}; }
    var r = Registry { scope_owner: s.owner, capacity: capacity, tree: component_scopes::begin() };
    assert(component_scopes::add(r.tree, -1) == 0);
    for i in capacity {
        let slot = component_scopes::add(r.tree, 0);
        component_scopes::retire(r.tree, component_scopes::handle(r.tree, slot));
    }
    return r;
}
fn root(r: const Registry&) -> component_scopes::Handle { return component_scopes::handle(r.tree, 0); }
fn accepts(r: const Registry&, s: const async_tasks::Scope&, child: component_scopes::Handle) -> bool {
    bound(r, s) && s.active && !r.closed && component_scopes::accepts(r.tree, child)
}
fn find(r: const Registry&, s: const async_tasks::Scope&, key: i64, parent: component_scopes::Handle = component_scopes::Handle { tree: 0, slot: 0, generation: 0 }) -> component_scopes::Handle {
    if !bound(r, s) || !s.active || r.closed { return component_scopes::Handle {}; }
    let scoped = parent.tree != 0 || parent.slot != 0 || parent.generation != 0;
    if scoped && !component_scopes::accepts(r.tree, parent) { return component_scopes::Handle {}; }
    let parent_slot = if scoped { parent.slot } else { -1 };
    var found = component_scopes::Handle {};
    var matches: i32 = 0;
    for i in r.capacity {
        let slot = i + 1;
        if r.keys[i] == key && component_scopes::live(r.tree, slot) &&
            (!scoped || r.tree.nodes[slot].parent == parent_slot) {
            matches++; found = component_scopes::handle(r.tree, slot);
        }
    }
    // Unqualified lookup is retained for flat/global keys, but fails closed
    // when nested parents make the key ambiguous.
    if matches == 1 { return found; }
    return component_scopes::Handle {};
}
// The zero-tree/zero-slot/zero-generation parent is the existing flat-root
// default. An explicit parent is only a lifetime relationship; it does not
// add a second scheduler or a new value/result ABI.
fn mount(r: Registry&, s: const async_tasks::Scope&, key: i64, parent: component_scopes::Handle = component_scopes::Handle { tree: 0, slot: 0, generation: 0 }) -> component_scopes::Handle {
    if !bound(r, s) || !s.active || r.closed || !component_scopes::live(r.tree, 0) { return component_scopes::Handle {}; }
    let nested = parent.tree != 0 || parent.slot != 0 || parent.generation != 0;
    if nested && !component_scopes::accepts(r.tree, parent) { return component_scopes::Handle {}; }
    let parent_slot = if nested { parent.slot } else { 0 };
    if nested && parent_slot > 0 && (r.retiring & ((1 as u64) << (parent_slot - 1))) != 0 { return component_scopes::Handle {}; }
    for i in r.capacity {
        let retiring = (r.retiring & ((1 as u64) << i)) != 0;
        let existing_parent = r.tree.nodes[i + 1].parent;
        if r.keys[i] == key && (retiring || component_scopes::live(r.tree, i + 1)) && existing_parent == parent_slot { return component_scopes::Handle {}; }
    }
    for i in r.capacity {
        let slot = i + 1;
        if (r.retiring & ((1 as u64) << i)) != 0 || component_scopes::live(r.tree, slot) ||
            r.tree.nodes[slot].generation >= async_tasks::MAX { continue; }
        if nested && (parent_slot == slot || component_scopes::descendant(r.tree, parent_slot, slot)) { continue; }
        var live_descendant = false;
        for candidate in r.tree.count {
            if candidate != slot && component_scopes::live(r.tree, candidate) &&
                component_scopes::descendant(r.tree, candidate, slot) { live_descendant = true; }
        }
        if live_descendant { continue; }
        // Set the prospective parent before remount: remount itself validates
        // that parent is live. Restore the old topology if any remount guard
        // rejects the transition.
        let old_parent = r.tree.nodes[slot].parent;
        r.tree.nodes[slot].parent = parent_slot;
        if component_scopes::remount(r.tree, slot) {
            r.keys[i] = key; return component_scopes::handle(r.tree, i + 1);
        }
        r.tree.nodes[slot].parent = old_parent;
    }
    return component_scopes::Handle {};
}
fn start<T>(r: Registry&, s: async_tasks::Scope&, pool: async_tasks::Store<T>&, child: component_scopes::Handle, request: async_tasks::Request, timeout_ms: i64 = -1) -> async_tasks::Task<T> {
    if child.slot < 1 || child.slot > r.capacity || !accepts(r, s, child) {
        return async_tasks::Task<T> { admission: async_tasks::Error { kind: async_tasks::DISPOSED } };
    }
    let task = async_tasks::start(s, pool, request, timeout_ms);
    if task.admission.kind == 0 { r.bindings[task.ticket.slot] = Binding { child: child, ticket: task.ticket }; }
    return task;
}
fn retire(r: Registry&, s: async_tasks::Scope&, child: component_scopes::Handle) -> bool {
    if !bound(r, s) || r.closed || !component_scopes::accepts(r.tree, child) { return false; }
    // Revoke publication authority for the entire selected subtree first.
    let removed = component_scopes::retire(r.tree, child);
    if removed == 0 { return false; }
    if child.slot == 0 { r.closed = true; }
    for i in r.capacity { if (removed & ((1 as u64) << (i + 1))) != 0 { r.retiring |= (1 as u64) << i; } }
    for binding in r.bindings {
        if binding.child.tree == r.tree.identity && binding.child.slot > 0 && binding.child.slot <= r.capacity &&
            (removed & ((1 as u64) << binding.child.slot)) != 0 {
            async_tasks::cancel(s, binding.ticket);
        }
    }
    return true;
}
fn reclaim(r: Registry&, s: async_tasks::Scope&) -> i32 {
    // Hosts must process dequeued commands before calling this. A late host
    // callback remains harmless through canonical task generation checks.
    if !bound(r, s) || !s.active || s.count != 0 { return 0; }
    var blocked: u64 = 0;
    for binding, i in r.bindings {
        if binding.child.tree != r.tree.identity || binding.child.slot < 1 || binding.child.slot > r.capacity { continue; }
        let bit = (1 as u64) << (binding.child.slot - 1);
        if (r.retiring & bit) == 0 { continue; }
        if async_tasks::valid(s, binding.ticket) && !async_tasks::release(s, binding.ticket) { blocked |= bit; }
        else { r.bindings[i] = Binding {}; }
    }
    // A live bound subscription is an external sink authority. Reclaim waits
    // for the explicit retire_streams adapter to revoke it, even if the
    // provider scope has already stopped and can no longer accept a callback.
    for binding in r.stream_bindings {
        if !binding.active || binding.child.tree != r.tree.identity || binding.child.slot < 1 || binding.child.slot > r.capacity { continue; }
        let bit = (1 as u64) << (binding.child.slot - 1);
        if (r.retiring & bit) != 0 { blocked |= bit; }
    }
    // A parent cannot be reused while any retired descendant remains blocked
    // by a join pin or an undrained task. Propagate blocked child slots through
    // the existing Tree.parent chain before clearing retiring bits.
    for child in r.capacity {
        if (blocked & ((1 as u64) << child)) == 0 { continue; }
        var at = r.tree.nodes[child + 1].parent;
        for depth in 32 {
            if at <= 0 || at >= r.tree.count { break; }
            blocked |= (1 as u64) << (at - 1);
            at = r.tree.nodes[at].parent;
        }
    }
    var reclaimed: i32 = 0;
    for i in r.capacity {
        let bit = (1 as u64) << i;
        if (r.retiring & bit) != 0 && (blocked & bit) == 0 {
            r.retiring &= ~bit; r.keys[i] = 0; reclaimed++;
        }
    }
    return reclaimed;
}
fn release<T>(r: Registry&, s: async_tasks::Scope&, pool: async_tasks::Store<T>&, child: component_scopes::Handle, task: async_tasks::Task<T>) -> bool {
    if !bound(r, s) || !s.active || s.count != 0 || task.admission.kind != 0 ||
        child.tree != r.tree.identity || child.slot < 1 || child.slot > r.capacity || task.ticket.slot < 0 || task.ticket.slot >= 32 { return false; }
    let binding = r.bindings[task.ticket.slot];
    if !same_child(binding.child, child) || !async_tasks::same(binding.ticket, task.ticket) { return false; }
    // All registry, child and token checks precede canonical storage mutation.
    if !async_tasks::release(s, pool, task) { return false; }
    r.bindings[task.ticket.slot] = Binding {}; return true;
}
