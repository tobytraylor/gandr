---
title: "Streaming initial HTML"
description: "Send a useful shell before all async data is ready."
eyebrow: "BUILDING APPS"
---

# Streaming initial HTML

Send a useful shell before all async data is ready.

Looking for the animation? Open [How async requests start](../concepts/async-dispatch.md)
and its embedded animation. It illustrates requests,
renderer visits, slots and later patches. The Code/Preview example below runs
the actual compiled streaming implementation.

The compiler can generate an initial output stream from a supported static GSX
tree. Independent async calls start when their inputs are ready. The renderer
sends the available HTML and leaves slots for pending values. Faster results
can arrive first without changing their position in the page.

<!-- gandr:example {"ref":"ExampleStreamingOutputPlayer"} -->

**`streaming/Component.gsx`**

```gsx
// Minimal B234 source: static structure plus two independent async values.
fn Metric(value: i64) {
    return
    <p>{value}</p>
    ;
}

fn App() {
    signal input = 17;
    signal first = loadPair(input);
    signal second = loadPair(input + 10);
    signal total = first + second;
    return
    <main>
        <h1>Streaming output</h1>
        <section>
            <Metric value={first} />
            <Metric value={second} />
            <Metric value={total} />
        </section>
    </main>
    ;
}
```


**`async/Parallel.gsx`**

```gsx
// Scalar async functions shared by standalone and component examples.
extern async fn fetchNumber(id: i64) -> i64;

fn twice(value: i64) -> i64 {
    return value * 2;
}

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return twice(first + second);
}

async fn App(id: i64) -> i64 {
    let pair = loadPair(id);
    let extra = fetchNumber(id + 2);
    return pair + extra;
}
```


**`streaming/support.goose`**

```goose
// Host request description; the transport executes it without blocking.
namespace stream_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```


**`streaming/conformance.goose`**

```goose
// Executable proof: generated regions emit a shell and slots before all
// requests finish, then reveal an out-of-order sibling patch.
import std;
import stream_model_stream;
import async_tasks from "../../packages/runtime/tasks";
import region_server from "../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace stream = stream_model_stream;
namespace q = async_tasks;

fn collect(m: stream::Stream&, now: i64, out: u8[>..]&, patches: i32&, whole_heading: bool&) {
    loop {
        let packet, ok = stream::next(m, now); if !ok { break; }
        if packet.kind == 1 {
            let bytes = packet.bytes[..packet.size];
            if bytes == "<h1>Streaming output</h1>" { whole_heading = true; }
            out.append(bytes);
        }
        if packet.kind == 2 { patches++; }
    }
}
fn main() {
    var m = stream::begin(0, 0); var work: q::Work[8] = [q::Work {}; 8]; var count: i32 = 0;
    loop { let item, ok = stream::take_work(m); if !ok { break; } work[count] = item; count++; }
    assert(count == 4);
    var shell: u8[>..] = []; var patches: i32 = 0; var whole_heading = false;
    collect(m, 0, shell, patches, whole_heading);
    assert(whole_heading);
    assert(find(shell, "data-region=") >= 0);
    // The second async signal resolves first. Its slot may patch while the
    // first signal and the coherent total are still pending.
    assert(stream::complete(m, work[2].ticket, 200, "22"));
    assert(stream::complete(m, work[3].ticket, 200, "23"));
    collect(m, 1, shell, patches, whole_heading); assert(patches > 0 && find(shell, "90") >= 0);
    assert(m.owner.status == q::PENDING && !m.view.closed);
    assert(stream::complete(m, work[0].ticket, 200, "12"));
    assert(stream::complete(m, work[1].ticket, 200, "13"));
    collect(m, 2, shell, patches, whole_heading);
    assert(m.view.closed && m.owner.status == q::SUCCEEDED && find(shell, "140") >= 0);
    assert(m.runtime.items == 0);
    stream::dispose(m);
    print("PASS generated output stream shell, out-of-order slot patch, and disposal");
}
```


**`streaming/native-main.build`**

```text
c_sources = ["../../packages/server/transport.c"];
c_libs = ["uv", "pthread", "dl"];
c_flags_cc = ["-Wall", "-Wextra"];
```


**`streaming/native-main.goose`**

```goose
import http_policy from "../../packages/server/native";
// Focused standalone host for the same adapter imported by the main reactor.
import std;
import os;
import compiled_stream_server;
import async_tasks from "../../packages/runtime/tasks";
import region_server from "../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
extern fn r_start(port: i32, capacity: i32, deadline: i64, workers: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_status() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_timer(id: i64, token: i32, delay: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, bytes: const u8[:]) -> bool;
extern fn r_stats(out: u8[>..]&);
extern fn r_finish() -> i32;
struct Backend { id: i64 = 0, value: i64 = 0 }
var backend: Backend[128];
fn main() {
    let argv = args(); assert(argv.len == 2); let port, ok = parse_int(argv[1]);
    assert(ok && port >= 5575 && port <= 5599);
    compiled_stream_server::load_assets();
    assert(r_start(port as i32, 128, 2500, 2) == 0);
    var bytes: u8[>..] = [];
    loop {
        let kind = http_policy::next(); if kind == 0 { break; }
        let id = r_id(); let slot = id % 128; bytes.clear(); r_data(bytes);
        if kind == 1 {
            if compiled_stream_server::handle(id, port as i32, bytes) { continue; }
            if bytes.starts_with("/compiled-async/input/") {
                let number, valid = parse_int(bytes[22..]);
                if !valid { r_reply_type(id, 400, 0, "invalid input"); continue; }
                backend[slot] = Backend { id: id, value: number };
                assert(r_timer(id, 1, if number < 25 { 550 } else { 150 })); continue;
            }
            if bytes == "/stats" { var stats: u8[>..] = []; r_stats(stats); r_reply_type(id, 200, 6, stats); continue; }
            var file: u8[>..] = [];
            if bytes == "/solid-bridge.js" || bytes == "/task-bridge.js" || bytes == "/stream-clock.js" ||
                bytes == "/vendor/runtime.js" || bytes == "/vendor/memory.js" || bytes == "/vendor/float.js" || bytes == "/vendor/math.js" {
                var path: u8[>..] = []; path.append("packages/browser"); path.append(bytes);
                if read_file(path, file) { r_reply_type(id, 200, 2, file); continue; }
            }
            r_reply_type(id, 404, 0, "missing");
        } else if kind == 2 {
            if compiled_stream_server::complete(id, r_token(), r_status(), bytes) { continue; }
            if backend[slot].id == id { var result: u8[>..] = []; format(result, backend[slot].value); r_reply_type(id, 200, 0, result); }
        } else if kind == 5 { compiled_stream_server::writable(id); }
        else if kind == 3 { compiled_stream_server::closed(id); if backend[slot].id == id { backend[slot] = Backend {}; } }
    }
    assert(r_finish() == 0);
}
```


**`streaming/native-server.goose`**

```goose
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
```
<!-- /gandr:example -->

## From source to the response

The compiler records the component structure and expression dependencies while
reading GSX. It emits typed producers over Gandr's output runtime. This is the
same runtime that supplies bounded queues, output identities and shared render
deadlines; the application does not handwrite a producer graph.

Each value has a slot. The HTML interpreter escapes ready values, emits a hole
for a pending slot, and later sends an HTML patch for that identity. A small
browser helper places patches. Tasks, continuation state, readiness decisions
and HTML generation stay in Goose.

The bounded [Loading stream source](../../../examples/streaming/LoadingComponent.gsx) records
the next boundary integration: a static fallback is emitted at the same shared
deadline and the completed child later targets that output region. It remains a
source-backed bounded integration; it does not add dynamic boundaries or a
second per-component wait.

## Completing and activating

The native connection remains open while its component work completes. A slow
reader pauses output production at the bounded transport; disconnecting cancels
the request's work. Once all work is done, the server sends the valid completed
state and matching page Wasm. Activation copies those values without fetching
them again. It does not transfer sockets or pending native continuations.

The current demo uses immediate slots. The renderer also accepts an explicit
shared initial wait budget through its native host API. It never restarts that
budget for each value, and it does not treat render waiting as a query timeout.
Application/page configuration for this policy remains on the roadmap.

## Current scope

This initial read-only profile supports static components, main/section/h1/p/
footer/div elements without attributes, integer/boolean displayed values and
literal text of at most128 UTF-8 bytes per node. The root, elements and dynamic
value slots together must fit32 output regions. Compiler diagnostics reject
unsupported forms.

Streaming Errored/Reveal boundaries, keyed/dynamic children, event attributes,
rich displayed values and activation before the response finishes are not
supported here. Existing completed-response profiles keep their own
broader contracts. Without JavaScript, the shell appears but late patches cannot
be placed. After-header failure terminates an incomplete response.

Early concurrent requests also work in Solid2. Gandr's language-level difference
is the automatic scheduling of eligible independent async let bindings. See
[how async requests start](../concepts/async-dispatch.md) for the balanced comparison.
