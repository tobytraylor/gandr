// Scoped, single-consumer streams of renderer-neutral nodes.
namespace regions;
import std;
const MAX:      i64 = 0x7fffffffffffffff;
const NONE:     i32 = 0; const LIVE: i32 = 1; const DONE: i32 = 2;
const FAILED:   i32 = 3; const CANCELLED: i32 = 4;
const OK:       i32 = 1; const BLOCKED: i32 = 0; const INVALID: i32 = -1;
const CAPACITY: i32 = -2;
const TEXT:     i32 = 1; const LEAF: i32 = 2; const ELEMENT: i32 = 3; const CHILD: i32 = 4; const BINDING: i32 = 5;
const MAIN:     i32 = 1; const SECTION: i32 = 2; const H1: i32 = 3;
const P:        i32 = 4; const FOOTER: i32 = 5; const DIV: i32 = 6;
// Handles are generation-qualified. A reclaimed slot may be reused, but an
// old output reference must never become authoritative for its replacement.
struct OutputHandle { owner: i64 = 0, slot: i32 = -1, generation: i64 = 0 }
struct Node {
    kind:  i32     = 0, tag: i32 = 0, size: i32 = 0,
    bytes: u8[128] = [0; 128], child: OutputHandle = OutputHandle {},
}
struct Config {
    regions:    i32 = 32, items: i32 = 64, bytes: i32 = 8192,
    per_region: i32 = 4, io: i32 = 8,
}
struct ComponentInstance {
    state:        i32     = NONE, generation: i64 = 0, parent: OutputHandle = OutputHandle {}, attached: bool = false, reader: bool = false,
    ready:        bool    = false, started: bool = false, output_wait: bool = false, io_wait: bool = false,
    error:        i32     = 0, head: i32 = 0, count: i32 = 0,
    fallback:     Node    = Node {},
    reveal_group: i32     = -1, reveal_order: i32 = 0, reveal_slot: i32 = -1, reveal_count: i32 = 0,
    queue:        Node[4] = [Node {}; 4],
}
fn set_fallback(s: Runtime&, h: OutputHandle, bytes: const u8[:]) -> bool {
    if !live(s, h) || bytes.len > 128 { return false; }
    var n = Node { kind: TEXT, size: bytes.len as i32 }; for c, i in bytes { n.bytes[i] = c; }
    s.entries[h.slot].fallback = n; return true;
}
fn set_reveal(s: Runtime&, h: OutputHandle, group: i32, order: i32, slot: i32, count: i32) -> bool {
    if !live(s, h) || group < 0 || order < 1 || order > 3 || slot < 0 || count < 1 || slot >= count { return false; }
    s.entries[h.slot].reveal_group = group; s.entries[h.slot].reveal_order = order; s.entries[h.slot].reveal_slot = slot; s.entries[h.slot].reveal_count = count; return true;
}
fn reveal_ready(s: const Runtime&, h: OutputHandle) -> bool {
    if !valid(s, h) || s.entries[h.slot].reveal_group < 0 { return true; }
    let group = s.entries[h.slot].reveal_group; let order = s.entries[h.slot].reveal_order; let slot = s.entries[h.slot].reveal_slot;
    if order == 3 { return true; }
    for i in s.count { if s.entries[i].reveal_group != group { continue; }
        if order == 2 { if !s.entries[i].started { return false; } }
        else if s.entries[i].reveal_slot < slot && !s.entries[i].started { return false; }
    }
    return true;
}
struct Lease { owner: i64 = 0, slot: i32 = -1, generation: i64 = 0 }
struct Permit { active: bool = false, generation: i64 = 0, region: OutputHandle = OutputHandle {} }
struct Runtime {
    owner:   i64                   = 0, active: bool = false, config: Config = Config {},
    entries: ComponentInstance[32] = [ComponentInstance {}; 32], count: i32 = 0, cursor: i32 = 0,
    permits: Permit[32]            = [Permit {}; 32], io_count: i32 = 0,
    items:   i32                   = 0, bytes: i32 = 0, peak_items: i32 = 0, peak_bytes: i32 = 0,
    peak_io: i32                   = 0, turns: i64 = 0, blocked: i64 = 0,
}
struct Frames<T> { owner: i64, values: T[32] }
var next_owner: i64 = 1;
fn runtime(config: Config = Config {}) -> Runtime {
    assert(next_owner < MAX); let owner = next_owner; next_owner++;
    let valid = config.regions > 0 && config.regions <= 32 && config.items >= config.regions && config.items <= 128 &&
        config.bytes >= config.regions * 160 && config.bytes <= 20480 && config.per_region > 0 && config.per_region <= 4 &&
        config.io > 0 && config.io <= 32;
    return Runtime { owner: owner, active: valid, config: config };
}
fn frames<T>(s: const Runtime&, seed: T) -> Frames<T> { Frames<T> { owner: s.owner, values: [seed; 32] } }
fn same(a: OutputHandle, b: OutputHandle) -> bool { a.owner == b.owner && a.slot == b.slot && a.generation == b.generation }
fn handle(s: const Runtime&, slot: i32) -> OutputHandle {
    if slot < 0 || slot >= s.count || s.entries[slot].state == NONE { return OutputHandle {}; }
    return OutputHandle { owner: s.owner, slot: slot, generation: s.entries[slot].generation };
}
fn valid(s: const Runtime&, h: OutputHandle) -> bool {
    h.owner == s.owner && s.owner != 0 && h.slot >= 0 && h.slot < s.count && h.generation > 0 &&
        s.entries[h.slot].state != NONE && s.entries[h.slot].generation == h.generation
}
fn live(s: const Runtime&, h: OutputHandle) -> bool { s.active && valid(s, h) && s.entries[h.slot].state == LIVE }
fn accepts(s: const Runtime&, h: OutputHandle) -> bool {
    if !s.active || !valid(s, h) { return false; }
    return s.entries[h.slot].state == LIVE || s.entries[h.slot].state == DONE;
}
fn status(s: const Runtime&, h: OutputHandle) -> i32 { if valid(s, h) { s.entries[h.slot].state } else { NONE } }
fn claim_reader(s: Runtime&, h: OutputHandle) -> bool {
    if !s.active || !valid(s, h) || s.entries[h.slot].reader { return false; }
    s.entries[h.slot].reader = true; return true;
}
fn release_reader(s: Runtime&, h: OutputHandle) -> bool {
    if !valid(s, h) || !s.entries[h.slot].reader { return false; }
    s.entries[h.slot].reader = false; return true;
}
fn create(s: Runtime&, parent: OutputHandle = OutputHandle {}) -> OutputHandle {
    if !s.active || (!same(parent, OutputHandle {}) && !accepts(s, parent)) { return OutputHandle {}; }
    var slot: i32 = -1;
    for i in s.config.regions { if i >= s.count || s.entries[i].state == NONE { slot = i; break; } }
    if slot < 0 || slot >= s.config.regions { return OutputHandle {}; }
    if slot >= s.count { s.count = slot + 1; }
    let previous = s.entries[slot].generation;
    if previous >= MAX - 1 { return OutputHandle {}; }
    let generation = previous + 1;
    let h = OutputHandle { owner: s.owner, slot: slot, generation: generation };
    s.entries[slot] = ComponentInstance { state: LIVE, generation: generation, parent: parent, ready: true }; return h;
}
// Compile-time function argument Init constructs owned producer state, not a stored closure.
fn output<A, T, Init>(s: Runtime&, pool: Frames<T>&, parent: OutputHandle, arg: A) -> OutputHandle {
    if pool.owner != s.owner { return OutputHandle {}; }
    let h = create(s, parent); if h.slot < 0 { return h; }
    pool.values[h.slot] = Init(s, h, arg); return h;
}
fn wake(s: Runtime&, h: OutputHandle) -> bool {
    if !live(s, h) { return false; } s.entries[h.slot].ready = true; return true;
}
fn next_ready(s: Runtime&) -> OutputHandle, bool {
    if !s.active { return OutputHandle {}, false; }
    for offset in s.count {
        let i = (s.cursor + offset) % s.count;
        if s.entries[i].state == LIVE && s.entries[i].ready {
            s.entries[i].ready = false; s.cursor = (i + 1) % s.count; s.turns++;
            return handle(s, i), true;
        }
    }
    return OutputHandle {}, false;
}
fn text(bytes: const u8[:], tag: i32 = 0) -> Node {
    if bytes.len > 128 || tag < 0 || tag > 6 { return Node {}; }
    var n = Node { kind: if tag == 0 { TEXT } else { LEAF }, tag: tag, size: bytes.len as i32 };
    for c, i in bytes { n.bytes[i] = c; } return n;
}
fn binding(bytes: const u8[:], index: i32) -> Node {
    if bytes.len > 128 || index < 0 || index >= 64 { return Node {}; }
    var n = Node { kind: BINDING, tag: index, size: bytes.len as i32 };
    for c, i in bytes { n.bytes[i] = c; } return n;
}
fn child(h: OutputHandle, tag: i32 = 0) -> Node {
    if tag < 0 || tag > 6 { return Node {}; }
    Node { kind: if tag == 0 { CHILD } else { ELEMENT }, tag: tag, child: h }
}
// Charge the complete fixed-size owned record, not just its text payload.
fn cost(n: const Node&) -> i32 { 160 }
fn reserved(s: const Runtime&, writer: OutputHandle) -> i32 {
    var count: i32 = 0;
    for i in s.config.regions {
        if i != writer.slot && (i >= s.count || (s.entries[i].state == LIVE && s.entries[i].count == 0)) { count++; }
    }
    return count;
}
fn node_valid(s: const Runtime&, h: OutputHandle, n: const Node&) -> bool {
    if n.size < 0 || n.size > 128 { return false; }
    if n.kind == TEXT || n.kind == LEAF {
        return if n.kind == TEXT { n.tag == 0 } else { n.tag >= 1 && n.tag <= 6 };
    }
    if n.kind == BINDING { return n.tag >= 0 && n.tag < 64; }
    return (n.kind == CHILD || n.kind == ELEMENT) && n.size == 0 &&
        (if n.kind == CHILD { n.tag == 0 } else { n.tag >= 1 && n.tag <= 6 }) &&
        valid(s, n.child) && s.entries[n.child.slot].state != CANCELLED &&
        same(s.entries[n.child.slot].parent, h) && !s.entries[n.child.slot].attached;
}
fn emit(s: Runtime&, h: OutputHandle, n: Node) -> i32 {
    if !live(s, h) || !node_valid(s, h, n) { return INVALID; }
    if cost(n) > s.config.bytes { return CAPACITY; }
    // Preserve one progress record for each other producer, including ancestors
    // whose child-reference output has not reached the renderer yet.
    let reserve = reserved(s, h);
    if s.entries[h.slot].count >= s.config.per_region || s.items + 1 + reserve > s.config.items ||
        s.bytes + cost(n) + reserve * 160 > s.config.bytes {
        s.entries[h.slot].output_wait = true; s.blocked++; return BLOCKED;
    }
    let i = (s.entries[h.slot].head + s.entries[h.slot].count) % 4;
    s.entries[h.slot].queue[i] = n; s.entries[h.slot].count++; s.items++; s.bytes += cost(n);
    s.entries[h.slot].started = true;
    if n.kind == CHILD || n.kind == ELEMENT { s.entries[n.child.slot].attached = true; }
    if s.items > s.peak_items { s.peak_items = s.items; } if s.bytes > s.peak_bytes { s.peak_bytes = s.bytes; }
    s.entries[h.slot].output_wait = false; return OK;
}
fn wake_output(s: Runtime&) {
    for i in s.count { if s.entries[i].output_wait && s.entries[i].state == LIVE { s.entries[i].ready = true; } }
}
fn take(s: Runtime&, h: OutputHandle) -> Node, bool {
    if !valid(s, h) || s.entries[h.slot].count == 0 { return Node {}, false; }
    let n = s.entries[h.slot].queue[s.entries[h.slot].head];
    s.entries[h.slot].head = (s.entries[h.slot].head + 1) % 4; s.entries[h.slot].count--;
    s.items--; s.bytes -= cost(n); wake_output(s); return n, true;
}
// The renderer calls detach only after the corresponding child reference has
// left its parent queue and the host has removed the child range. Do not clear
// attached merely because take() consumed a reference: the renderer may still
// retain that target for later patches.
fn detach(s: Runtime&, parent: OutputHandle, child: OutputHandle) -> bool {
    if !valid(s, parent) || !valid(s, child) || !same(s.entries[child.slot].parent, parent) { return false; }
    for i in s.count {
        let entry = s.entries[i];
        for offset in entry.count {
            let index = (entry.head + offset) % 4;
            let n = entry.queue[index];
            if (n.kind == CHILD || n.kind == ELEMENT) && same(n.child, child) { return false; }
        }
    }
    if !s.entries[child.slot].attached { return false; }
    s.entries[child.slot].attached = false; return true;
}
fn reclaim(s: Runtime&, h: OutputHandle) -> bool {
    if !valid(s, h) || s.entries[h.slot].state == LIVE || s.entries[h.slot].count != 0 || s.entries[h.slot].attached || s.entries[h.slot].reader { return false; }
    for i in s.count {
        let candidate = handle(s, i);
        // A parent cannot be recycled while any descendant still has an
        // identity, even if that descendant is terminal.  Terminal regions
        // may retain queued output or renderer/task authority; requiring
        // bottom-up reclaim makes the subtree drain contract explicit and
        // prevents a parent generation from orphaning those resources.
        if i != h.slot && descendant(s, candidate, h) && s.entries[i].state != NONE { return false; }
    }
    for permit in s.permits { if permit.active && (same(permit.region, h) || descendant(s, permit.region, h)) { return false; } }
    let generation = s.entries[h.slot].generation;
    s.entries[h.slot] = ComponentInstance { generation: generation }; return true;
}
fn finish(s: Runtime&, h: OutputHandle) -> bool {
    if !live(s, h) { return false; }
    for permit in s.permits { if permit.active && same(permit.region, h) { return false; } }
    s.entries[h.slot].state = DONE; s.entries[h.slot].ready = false;
    var parent = s.entries[h.slot].parent;
    for depth in 32 { if !valid(s, parent) { break; } wake(s, parent); parent = s.entries[parent.slot].parent; }
    return true;
}
fn finish_tree(s: Runtime&, h: OutputHandle) -> bool {
    if !live(s, h) { return false; }
    for i in s.count { let child = handle(s, i); if i != h.slot && descendant(s, child, h) && s.entries[i].state == LIVE { return false; } }
    return finish(s, h);
}
fn ready_tree(s: const Runtime&, h: OutputHandle) -> bool {
    if !valid(s, h) { return false; }
    for i in s.count { let child = handle(s, i); if i != h.slot && descendant(s, child, h) && s.entries[i].state == LIVE { return false; } }
    return true;
}
fn descendant(s: const Runtime&, h: OutputHandle, ancestor: OutputHandle) -> bool {
    if !valid(s, h) || !valid(s, ancestor) { return false; }
    var current = h;
    for depth in 32 {
        if same(current, ancestor) { return true; }
        current = s.entries[current.slot].parent; if !valid(s, current) { return false; }
    }
    return false;
}
fn acquire(s: Runtime&, h: OutputHandle) -> Lease {
    if !live(s, h) { return Lease {}; }
    if s.io_count >= s.config.io { s.entries[h.slot].io_wait = true; return Lease {}; }
    for i in 32 {
        if !s.permits[i].active && s.permits[i].generation < MAX {
            let gen = s.permits[i].generation + 1;
            s.permits[i] = Permit { active: true, generation: gen, region: h };
            s.io_count++; if s.io_count > s.peak_io { s.peak_io = s.io_count; }
            s.entries[h.slot].io_wait = false;
            return Lease { owner: s.owner, slot: i as i32, generation: gen };
        }
    }
    return Lease {};
}
fn release(s: Runtime&, lease: Lease) -> bool {
    if lease.owner != s.owner || lease.slot < 0 || lease.slot >= 32 || !s.permits[lease.slot].active ||
        s.permits[lease.slot].generation != lease.generation { return false; }
    s.permits[lease.slot].active = false; s.io_count--;
    for i in s.count { if s.entries[i].io_wait && s.entries[i].state == LIVE { s.entries[i].ready = true; } }
    return true;
}
fn stop(s: Runtime&, h: OutputHandle, state: i32, error: i32) -> bool {
    if !s.active || !valid(s, h) || s.entries[h.slot].state == CANCELLED || s.entries[h.slot].state == FAILED { return false; }
    for i in s.count {
        let t = handle(s, i);
        if descendant(s, t, h) {
            s.entries[i].state = if same(t, h) { state } else { CANCELLED };
            s.entries[i].error = error; s.entries[i].ready = false;
            s.entries[i].output_wait = false; s.entries[i].io_wait = false;
            loop { let n, ok = take(s, t); if !ok { break; } }
            for j in 32 { if s.permits[j].active && same(s.permits[j].region, t) {
                release(s, Lease { owner: s.owner, slot: j as i32, generation: s.permits[j].generation });
            } }
        }
    }
    return true;
}
fn cancel(s: Runtime&, h: OutputHandle) -> bool { stop(s, h, CANCELLED, 0) }
fn fail(s: Runtime&, h: OutputHandle, error: i32) -> bool { stop(s, h, FAILED, error) }
fn dispose(s: Runtime&) {
    if !s.active { return; }
    for i in s.count { cancel(s, handle(s, i)); }
    s.active = false;
}
fn service<T, Step>(s: Runtime&, pool: Frames<T>&, budget: i32) -> i32 {
    if pool.owner != s.owner || budget < 0 { return 0; }
    var n: i32 = 0;
    while n < budget { let h, ok = next_ready(s); if !ok { break; } Step(s, pool.values[h.slot], h); n++; }
    return n;
}
fn service<T, C, Step>(s: Runtime&, pool: Frames<T>&, context: C&, budget: i32) -> i32 {
    if pool.owner != s.owner || budget < 0 { return 0; }
    var n: i32 = 0;
    while n < budget { let h, ok = next_ready(s); if !ok { break; } Step(s, pool.values[h.slot], h, context); n++; }
    return n;
}
