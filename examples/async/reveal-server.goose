// Native HTTP adapter; component values, continuations and publication are generated.
namespace reveal_server;
import std;
import os;
import base64;
import reveal_model;
import reveal_model_owner;
import reveal_model_tasks;
import async_tasks from "../../packages/runtime/tasks";
namespace model = reveal_model; namespace view = reveal_model_owner; namespace q = async_tasks;
extern fn r_now() -> i64;
extern fn r_get_timeout(id: i64, tag: i32, port: i32, path: const u8[:], timeout_ms: i64) -> bool;
extern fn r_request_timeout(id: i64, timeout_ms: i64) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame { id: i64 = 0, port: i32 = 0, state: view::Owner = view::empty(), next: i32 = 1, continuation_tag: i32 = 0, next_continuation_tag: i32 = -2, failed: bool = false, bindings: Binding[128] = [Binding {}; 128] }
var frames: Frame[16]; var wasm: u8[>..] = []; var css: u8[>..] = [];
struct Input { id: i64 = 0, item: i64 = 0 }
var inputs: Input[128];
fn load_assets() { assert(read_file("examples/async/reveal.css", css)); assert(read_file("build/public/reveal-boundaries.wasm", wasm)); }
fn drain(f: Frame&) {
    var admission_failed = false;
    loop {
        let work, ok = view::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE {
            if f.continuation_tag != 0 && !view::has_continuations(f.state) { r_cancel(f.id, f.continuation_tag); f.continuation_tag = 0; }
            for i in 128 { if f.bindings[i].tag != 0 && f.bindings[i].ticket.owner == work.ticket.owner { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CANCEL {
            for i in 128 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, work.ticket) { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CONTINUE {
            if f.continuation_tag != 0 { continue; }
            let tag = f.next_continuation_tag;
            if tag >= -1 || tag <= -2147483647 || !r_timer(f.id, tag, 0) {
                view::dispose(f.state); f.continuation_tag = 0; f.failed = true; admission_failed = true; continue;
            }
            f.next_continuation_tag -= 1; f.continuation_tag = tag;
        } else {
            let tag = f.next; f.next++;
            if work.request.operation != 1 || tag <= 0 || tag >= 0x7fffffff || f.bindings[tag % 128].tag != 0 {
                view::complete(f.state, work.ticket, 503, ""); continue;
            }
            f.bindings[tag % 128] = Binding { tag: tag, ticket: work.ticket };
            if !r_get_timeout(f.id, tag, f.port, work.request.bytes[..work.request.size], 15000) {
                f.bindings[tag % 128] = Binding {}; view::complete(f.state, work.ticket, 503, "");
            }
        }
    }
    if admission_failed { r_cancel(f.id, -1); r_reply_type(f.id, 503, 0, "async continuation admission failed"); }
}
fn publish(f: Frame&) {
    drain(f); if f.failed { return; } r_cancel(f.id, -1);
    if f.state.status == q::PENDING {
        let due = view::deadline(f.state);
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { view::dispose(f.state); drain(f); r_reply_type(f.id, 503, 0, "async signal deadline admission failed"); }
        return;
    }
    if f.state.status != q::SUCCEEDED || !f.state.has_view {
        r_reply_type(f.id, if f.state.status == q::TIMED_OUT { 504 } else { 502 }, 0, "initial async signal data failed"); return;
    }
    var out: u8[>..] = [];
    out.append("""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Reveal comparison</title><link rel="stylesheet" href="/customer.css"><link rel="stylesheet" href="/reveal.css"></head><body><main><header><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
    model::html(out, f.state.published);
    out.append("""</div><p>Diagnostic host state (outside the held view):</p><pre id="solid-task-status"></pre><button id="solid-dispose">Dispose component</button><p>Initial native SSR waits for ready data. Refresh retains the coherent view. Reset a section to replay only that group, or reset all three to compare matching requests. The third item completes quickly but waits for earlier items in sequential mode.</p></main><script id="solid-state" type="application/octet-stream" data-wasm="/reveal-boundaries.wasm">""");
    let image: model::State[1] = [f.state.published]; base64::encode(out, image.to_bytes());
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(f.id, 200, 1, out);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/reveal.css" { r_reply_type(id, 200, 4, css); return true; }
    if path.starts_with("/reveal-item/") {
        if !r_request_timeout(id, 15000) { r_reply_type(id, 503, 0, "Reveal input deadline admission failed"); return true; }
        let key, ok = parse_int(path[13..]); let item = (key / 10) % 10;
        if !ok || key < 111 || item < 1 || item > 4 || key % 10 < 1 || key % 10 > 3 { r_reply_type(id, 400, 0, "invalid Reveal item"); return true; }
        let slot = id % 128;
        if inputs[slot].id != 0 { r_reply_type(id, 503, 0, "Reveal input admission full"); return true; }
        inputs[slot] = Input { id: id, item: item };
        if !r_timer(id, 1, reveal_model_tasks::sync_1(item)) { inputs[slot] = Input {}; r_reply_type(id, 503, 0, "Reveal input timer admission full"); }
        return true;
    }
    if path == "/reveal-boundaries.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/reveal-boundaries" { return false; }
    if !r_request_timeout(id, 15000) { r_reply_type(id, 503, 0, "Reveal deadline admission failed"); return true; }
    let slot = id % 16; if frames[slot].id != 0 { r_reply_type(id, 503, 0, "async signal admission full"); return true; }
    frames[slot] = Frame { id: id, port: port, state: view::begin(r_now()) }; publish(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let input = inputs[id % 128];
    if input.id == id { var out: u8[>..] = []; format(out, input.item); r_reply_type(id, 200, 0, out); return true; }
    let slot = id % 16; if frames[slot].id != id { return false; }
    if tag < -1 { if frames[slot].continuation_tag != tag { return false; } frames[slot].continuation_tag = 0; view::advance(frames[slot].state, r_now()); view::continue_pending(frames[slot].state); publish(frames[slot]); return true; }
    view::advance(frames[slot].state, r_now());
    if tag > 0 {
        let binding = frames[slot].bindings[tag % 128];
        if binding.tag == tag { frames[slot].bindings[tag % 128] = Binding {}; view::complete(frames[slot].state, binding.ticket, status, body); }
    }
    publish(frames[slot]); return true;
}
fn closed(id: i64) {
    if inputs[id % 128].id == id { inputs[id % 128] = Input {}; return; }
    let slot = id % 16; if frames[slot].id != id { return; }
    view::dispose(frames[slot].state); drain(frames[slot]); frames[slot] = Frame {};
}
