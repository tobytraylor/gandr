// Static component lifetimes. Task execution remains in the canonical B003 scopes.
namespace component_scopes;
import std;
import async_tasks;
struct Handle { tree: i64 = 0, slot: i32 = -1, generation: i64 = 0 }
struct Node { parent: i32 = -1, generation: i64 = 1, active: bool = true, initial_complete: bool = false }
struct Tree { identity: i64 = 0, count: i32 = 0, nodes: Node[64] = [Node {}; 64] }
fn empty() -> Tree { Tree {} }
fn begin() -> Tree { Tree { identity: async_tasks::identity() } }
fn add(t: Tree&, parent: i32) -> i32 {
    assert(t.identity != 0 && t.count < 64 && parent >= -1 && parent < t.count);
    let slot = t.count; t.nodes[slot] = Node { parent: parent }; t.count++; return slot;
}
fn live(t: const Tree&, slot: i32) -> bool { slot >= 0 && slot < t.count && t.nodes[slot].active }
fn handle(t: const Tree&, slot: i32) -> Handle {
    if !live(t, slot) { return Handle {}; }
    return Handle { tree: t.identity, slot: slot, generation: t.nodes[slot].generation };
}
fn accepts(t: const Tree&, h: Handle) -> bool {
    h.tree != 0 && h.tree == t.identity && live(t, h.slot) && h.generation == t.nodes[h.slot].generation
}
fn initial_done(t: Tree&, h: Handle) -> bool {
    if !accepts(t, h) { return false; } t.nodes[h.slot].initial_complete = true; return true;
}
fn descendant(t: const Tree&, slot: i32, parent: i32) -> bool {
    var at = slot; for depth in 64 { if at == parent { return true; } if at < 0 { return false; } at = t.nodes[at].parent; } return false;
}
fn retire(t: Tree&, h: Handle) -> u64 {
    if !accepts(t, h) { return 0; } var removed: u64 = 0;
    for i in t.count {
        if t.nodes[i].active && descendant(t, i, h.slot) {
            t.nodes[i].active = false; removed |= (1 as u64) << i;
        }
    }
    return removed;
}

// Renew a reserved static slot only after the generated owner has retired its old work.
fn remount(t: Tree&, slot: i32) -> bool {
    if slot < 0 || slot >= t.count || t.nodes[slot].active || t.nodes[slot].generation >= async_tasks::MAX { return false; }
    let parent = t.nodes[slot].parent; if parent >= 0 && !live(t, parent) { return false; }
    t.nodes[slot].generation++; t.nodes[slot].active = true; t.nodes[slot].initial_complete = false; return true;
}
