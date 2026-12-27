// HTML interpretation of typed region output; packet transport is host-owned.
namespace region_renderer;
import std;
import regions;
namespace r = regions;
const HTML:  i32 = 1; const BEGIN_PATCH: i32 = 2; const END_PATCH: i32 = 3;
const FINAL: i32 = 4; const SHELL_END: i32 = 5; const ERROR: i32 = 6;
struct Packet {
    kind: i32 = 0, target: r::OutputHandle = r::OutputHandle {}, status: i32 = 0,
    size: i32 = 0, bytes: u8[1024] = [0; 1024],
}
struct Walk { kind: i32 = 0, region: r::OutputHandle = r::OutputHandle {}, tag: i32 = 0 }
struct Renderer {
    owner:           i64      = 0, root: r::OutputHandle = r::OutputHandle {}, deadline: i64 = 0, now: i64 = 0,
    stack:           Walk[64] = [Walk {}; 64], depth: i32 = 0,
    deferred:        bool[32] = [false; 32], deferred_generation: i64[32] = [0; 32], cursor: i32 = 0,
    shell_done:      bool     = false, patch: bool = false, target: r::OutputHandle = r::OutputHandle {},
    prefix:          r::Node  = r::Node {}, has_prefix: bool = false,
    attached:        bool[32] = [false; 32], attached_generation: i64[32] = [0; 32],
    claimed:         bool[32] = [false; 32], claimed_generation: i64[32] = [0; 32],
    reader_released: bool     = false, closed: bool = false, error: i32 = 0,
    patch_bytes:     i32      = 0, max_patch_bytes: i32 = 32768,
}
fn renderer(s: r::Runtime&, root: r::OutputHandle, start: i64, budget: i64) -> Renderer {
    if !r::valid(s, root) || start < 0 || budget < 0 || start > r::MAX - budget || !r::claim_reader(s, root) { return Renderer { closed: true, error: 1 }; }
    var out = Renderer { owner: s.owner, root: root, deadline: start + budget, now: start, depth: 1 };
    out.stack[0] = Walk { kind: 1, region: root }; out.attached[root.slot] = true; out.attached_generation[root.slot] = root.generation;
    out.claimed[root.slot] = true; out.claimed_generation[root.slot] = root.generation; return out;
}
fn release_readers(v: Renderer&, s: Runtime&) {
    if v.reader_released { return; }
    for i in 32 { if v.claimed[i] {
        r::release_reader(s, r::OutputHandle { owner: v.owner, slot: i as i32, generation: v.claimed_generation[i] });
        v.claimed[i] = false;
    } }
    v.reader_released = true;
}
fn tag(n: i32) -> const u8[] {
    if n == r::MAIN { return "main"; } if n == r::SECTION { return "section"; }
    if n == r::H1 { return "h1"; } if n == r::P { return "p"; }
    if n == r::FOOTER { return "footer"; } return "div";
}
fn escaped(out: u8[>..]&, bytes: const u8[:]) {
    var start: i64 = 0;
    var i:     i64 = 0;
    while i < bytes.len {
        let c = bytes[i];
        let entity = if c == '&' { "&amp;" } else if c == '<' { "&lt;" }
            else if c == '>' { "&gt;" } else if c == '"' { "&quot;" }
            else if c == 39 { "&#39;" } else { "" };
        if entity.len > 0 {
            if i > start { out.append(bytes[start..i]); }
            out.append(entity); i++; start = i;
        } else { i++; }
    }
    if start < bytes.len { out.append(bytes[start..]); }
}
fn packet(kind: i32, target: r::OutputHandle, bytes: const u8[:] = "", status: i32 = 0) -> Packet {
    assert(bytes.len <= 1024); var p = Packet { kind: kind, target: target, status: status, size: bytes.len as i32 };
    for c, i in bytes { p.bytes[i] = c; } return p;
}
fn push(v: Renderer&, w: Walk) -> bool {
    if v.depth >= 64 { v.error = 2; v.closed = true; return false; }
    v.stack[v.depth] = w; v.depth++; return true;
}
fn node(v: Renderer&, s: r::Runtime&, n: r::Node) -> Packet, bool {
    var bytes: u8[>..] = [];
    if n.kind == r::BINDING {
        format(bytes, "<span data-gs-text=\"", n.tag, "\">"); escaped(bytes, n.bytes[..n.size]); bytes.append("</span>");
        return packet(HTML, v.target, bytes), true;
    }
    if n.kind == r::TEXT || n.kind == r::LEAF {
        if n.kind == r::LEAF { format(bytes, "<", tag(n.tag), ">"); }
        escaped(bytes, n.bytes[..n.size]);
        if n.kind == r::LEAF { format(bytes, "</", tag(n.tag), ">"); }
        return packet(HTML, v.target, bytes), true;
    }
    if !r::valid(s, n.child) || (v.attached[n.child.slot] && v.attached_generation[n.child.slot] == n.child.generation) || !r::claim_reader(s, n.child) { v.closed = true; v.error = 3; return Packet {}, false; }
    v.attached[n.child.slot] = true; v.attached_generation[n.child.slot] = n.child.generation;
    v.claimed[n.child.slot] = true; v.claimed_generation[n.child.slot] = n.child.generation;
    if n.kind == r::ELEMENT {
        if !push(v, Walk { kind: 2, tag: n.tag }) { return Packet {}, false; }
    }
    if !push(v, Walk { kind: 1, region: n.child }) { return Packet {}, false; }
    if n.kind == r::ELEMENT { format(bytes, "<", tag(n.tag), ">"); return packet(HTML, v.target, bytes), true; }
    return Packet {}, false;
}
fn step(v: Renderer&, s: r::Runtime&, now: i64) -> Packet, bool {
    if v.closed || v.owner != s.owner || now < v.now { return Packet {}, false; } v.now = now;
    if !s.active { v.closed = true; release_readers(v, s); return packet(ERROR, r::OutputHandle {}, "", r::CANCELLED), true; }
    // Each call has bounded control work as well as bounded payload.
    for turn in 256 {
        if v.has_prefix { v.has_prefix = false; let p, ok = node(v, s, v.prefix); if ok { return p, true; } if v.closed { break; } }
        if v.depth > 0 {
            let w = v.stack[v.depth - 1];
            if w.kind == 2 {
                v.depth--; var close: u8[>..] = []; format(close, "</", tag(w.tag), ">");
                return packet(HTML, v.target, close), true;
            }
            if !r::valid(s, w.region) { v.error = 5; v.closed = true; break; }
            let reveal_blocked = !r::reveal_ready(s, w.region);
            if reveal_blocked && !v.shell_done && now < v.deadline { return Packet {}, false; }
            if reveal_blocked {
                // Default collapsed=false keeps every static fallback visible;
                // only real child packets are held by Reveal ordering.
                if !v.shell_done && now < v.deadline { return Packet {}, false; }
                v.depth--; v.deferred[w.region.slot] = true; v.deferred_generation[w.region.slot] = w.region.generation;
                let fallback = s.entries[w.region.slot].fallback;
                if fallback.size > 0 { var bytes: u8[>..] = []; format(bytes, "<template data-region-fallback=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>"); bytes.append(fallback.bytes[..fallback.size]); format(bytes, "<template data-region=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>"); return packet(HTML, v.target, bytes), true; }
                var slot: u8[>..] = []; format(slot, "<template data-region=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>"); return packet(HTML, v.target, slot), true;
            }
            let n, available = r::take(s, w.region);
            if available { let p, ok = node(v, s, n); if ok { return p, true; } if v.closed { break; } continue; }
            let state = r::status(s, w.region);
            if state == r::LIVE && !v.shell_done && now < v.deadline { return Packet {}, false; }
            v.depth--;
            if state == r::LIVE {
                v.deferred[w.region.slot] = true; v.deferred_generation[w.region.slot] = w.region.generation;
                let fallback = s.entries[w.region.slot].fallback;
                if fallback.size > 0 {
                    var bytes: u8[>..] = []; format(bytes, "<template data-region-fallback=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>"); bytes.append(fallback.bytes[..fallback.size]); format(bytes, "<template data-region=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>");
                    return packet(HTML, v.target, bytes), true;
                }
                var slot: u8[>..] = []; format(slot, "<template data-region=\"", w.region.owner, "-", w.region.slot, "-", w.region.generation, "\"></template>");
                return packet(HTML, v.target, slot), true;
            }
            if state == r::FAILED { return packet(HTML, v.target, "<span data-region-error>Component failed</span>"), true; }
            continue;
        }
        if v.patch { v.patch = false; return packet(END_PATCH, v.target), true; }
        v.target = r::OutputHandle {};
        if !v.shell_done { v.shell_done = true; return packet(SHELL_END, v.target), true; }
        var pending = false;
        for offset in s.count {
            let i = (v.cursor + offset) % s.count;
            let h = r::handle(s, i);
            if !v.deferred[i] { continue; }
            if h.slot < 0 || v.deferred_generation[i] != h.generation { v.deferred[i] = false; continue; }
            pending = true;
            if !r::reveal_ready(s, h) { continue; }
            let n, ok = r::take(s, h);
            if ok {
                v.cursor = (i + 1) % s.count; v.target = h; v.patch = true; v.patch_bytes = 0;
                v.prefix = n; v.has_prefix = true; return packet(BEGIN_PATCH, h), true;
            }
            let state = r::status(s, h);
            if state != r::LIVE {
                v.deferred[i] = false; v.cursor = (i + 1) % s.count;
                return packet(FINAL, h, "", state), true;
            }
        }
        if !pending { v.closed = true; release_readers(v, s); } return Packet {}, false;
    }
    if v.closed { release_readers(v, s); return packet(ERROR, v.target, "", v.error), true; }
    return Packet {}, false;
}
fn next(v: Renderer&, s: r::Runtime&, now: i64) -> Packet, bool {
    let p, ok = step(v, s, now);
    if ok && p.kind == HTML && v.patch {
        if p.size > v.max_patch_bytes - v.patch_bytes {
            v.error = 4; v.closed = true; r::dispose(s); release_readers(v, s); return packet(ERROR, v.target, "", 4), true;
        }
        v.patch_bytes += p.size;
    }
    return p, ok;
}
fn deadline(v: const Renderer&) -> i64 { if !v.closed && !v.shell_done && v.now < v.deadline { v.deadline } else { -1 } }
