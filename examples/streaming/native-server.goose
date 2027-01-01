// Native transport adapter for the compiler-generated component producers.
namespace compiled_stream_server;
import std;
import os;
import base64;
import stream_model_stream;
import stream_model;
import stream_model_owner;
import async_tasks from "../../packages/runtime/tasks";
import region_server from "../../packages/runtime/output";
import region_server.renderer;
import region_server.http;
namespace generated = stream_model_stream;
namespace model = stream_model;
namespace owner = stream_model_owner;
namespace q = async_tasks;
namespace packets = region_renderer;
extern fn r_now() -> i64;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, bytes: const u8[:]) -> bool;
extern fn r_stream_begin(id: i64, status: i32, mime: i32) -> i32;
extern fn r_stream_write(id: i64, bytes: const u8[:]) -> i32;
extern fn r_stream_end(id: i64) -> i32;
extern fn r_stream_abort(id: i64) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame {
    id:       i64          = 0, port: i32 = 0, state: generated::Stream, phase: i32 = 0, next: i32 = 1,
    held:     bool         = false, packet: packets::Packet = packets::Packet {}, handoff_offset: i64 = 0,
    bindings: Binding[128] = [Binding {}; 128],
}
var frames:    Frame[4];
var placement: u8[>..] = [];
var wasm:      u8[>..] = [];
fn frame_slot(id: i64) -> i64 {
    if id <= 0 { return -1; }
    for i in frames.len { if frames[i].id == id { return i; } }
    return -1;
}
fn vacant_frame() -> i64 {
    for i in frames.len { if frames[i].id == 0 { return i; } }
    return -1;
}
fn load_assets() {
    assert(read_file("packages/browser/streaming.js", placement));
    assert(read_file("build/stream_output/client.wasm", wasm));
}
fn drain(f: Frame&) {
    loop {
        let work, ok = generated::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE || work.kind == q::CANCEL {
            for i in 128 {
                let entry = f.bindings[i];
                if entry.tag != 0 && (if work.kind == q::CANCEL_SCOPE { entry.ticket.owner == work.ticket.owner } else { q::same(entry.ticket, work.ticket) }) {
                    r_cancel(f.id, entry.tag); f.bindings[i] = Binding {};
                }
            }
        } else {
            let tag = f.next; f.next++;
            if tag <= 0 || tag >= 0x7fffffff || work.request.operation != 1 || f.bindings[tag % 128].tag != 0 {
                generated::complete(f.state, work.ticket, 503, ""); continue;
            }
            f.bindings[tag % 128] = Binding { tag: tag, ticket: work.ticket };
            if !r_get(f.id, tag, f.port, work.request.bytes[..work.request.size]) {
                f.bindings[tag % 128] = Binding {}; generated::complete(f.state, work.ticket, 503, "");
            }
        }
    }
}
fn schedule(f: Frame&) {
    r_cancel(f.id, -1);
    let task = owner::deadline(f.state.owner);
    let render = packets::deadline(f.state.view);
    let due = if task < 0 { render } else if render < 0 { task } else { min(task, render) };
    if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { r_stream_abort(f.id); }
}
fn pump(f: Frame&) {
    drain(f);
    if f.state.owner.status != q::PENDING && f.state.owner.status != q::SUCCEEDED { r_stream_abort(f.id); return; }
    for turn in 128 {
        if f.phase == 0 {
            let wrote = r_stream_write(f.id, "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Compiled component streaming</title><script src=\"/gandr-stream.js\"></script></head><body><div id=\"solid-view\">");
            if wrote < 0 { r_stream_abort(f.id); return; } if wrote == 0 { break; } f.phase = 1;
        } else if f.phase == 1 {
            if !f.held {
                let packet, ok = generated::next(f.state, r_now());
                if !ok { if f.state.view.closed { f.phase = 2; continue; } break; }
                f.packet = packet; f.held = true;
            }
            let wrote = output_http::packet(f.id, f.packet);
            if wrote < 0 { r_stream_abort(f.id); return; } if wrote == 0 { break; } f.held = false;
        } else if f.phase == 2 {
            if f.state.owner.status == q::PENDING { break; }
            if f.state.owner.status != q::SUCCEEDED || !model::valid(f.state.owner.published) { r_stream_abort(f.id); return; }
            // Activate only the completed pointer-free state. Pending native
            // sockets/continuations are never transferred to the browser.
            var bytes: u8[>..] = [];
            if f.handoff_offset == 0 { bytes.append("<script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"/compiler-streaming.wasm\">"); }
            let image: model::State[1] = [f.state.owner.published]; let raw = image.to_bytes();
            // Full chunks end on a base64 triple. Concatenation is one valid
            // image while every transport write stays below its16KiB bound.
            let size = min(8190, raw.len - f.handoff_offset);
            base64::encode(bytes, raw[f.handoff_offset..f.handoff_offset + size]);
            if f.handoff_offset + size == raw.len { bytes.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); }
            let wrote = r_stream_write(f.id, bytes);
            if wrote < 0 { r_stream_abort(f.id); return; } if wrote == 0 { break; }
            f.handoff_offset += size; if f.handoff_offset == raw.len { f.phase = 3; }
        } else if f.phase == 3 {
            let ended = r_stream_end(f.id);
            if ended < 0 { r_stream_abort(f.id); return; } if ended == 0 { break; } f.phase = 4; return;
        } else { return; }
    }
    schedule(f);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/gandr-stream.js" { r_reply_type(id, 200, 2, placement); return true; }
    if path == "/compiler-streaming.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/demos/compiler-streaming" { return false; }
    let slot = vacant_frame();
    if slot < 0 { r_reply_type(id, 503, 0, "streaming admission full"); return true; }
    if r_stream_begin(id, 200, 1) < 0 { r_reply_type(id, 400, 0, "streaming requires HTTP/1.1"); return true; }
    frames[slot] = Frame { id: id, port: port, state: generated::begin(r_now(), 0) };
    pump(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, bytes: const u8[:]) -> bool {
    let slot = frame_slot(id); if slot < 0 { return false; }
    generated::advance(frames[slot].state, r_now());
    if tag > 0 {
        let entry = frames[slot].bindings[tag % 128];
        if entry.tag == tag { frames[slot].bindings[tag % 128] = Binding {}; generated::complete(frames[slot].state, entry.ticket, status, bytes); }
    }
    pump(frames[slot]); return true;
}
fn writable(id: i64) { let slot = frame_slot(id); if slot >= 0 { pump(frames[slot]); } }
fn closed(id: i64) {
    let slot = frame_slot(id); if slot < 0 { return; }
    generated::dispose(frames[slot].state); drain(frames[slot]); frames[slot].id = 0;
}
