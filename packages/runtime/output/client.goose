import std;
import regions;
import renderer;
import demo;
import async_tasks from "../tasks";
namespace d = region_demo;
namespace q = async_tasks;
extern fn task_host_start(owner: i64, slot: i32, generation: i64, store: i32, operation: i32, key: i64, bytes: const u8[:]) -> bool;
extern fn task_host_cancel(owner: i64, slot: i32, generation: i64, store: i32);
extern fn task_host_cancel_scope(owner: i64);
extern fn task_host_body(out: u8[>..]&);
extern fn task_host_result(bytes: const u8[:]);
var model = d::begin();
var now: i64 = 0; var closed = false; var paused = false; var started = false;
fn drain_io() {
    loop {
        let w, ok = q::take_work(model.io.scope); if !ok { break; } let t = w.ticket;
        if w.kind == q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if w.kind == q::CANCEL { task_host_cancel(t.owner, t.slot, t.generation, t.store); }
        else if !task_host_start(t.owner, t.slot, t.generation, t.store, w.request.operation, w.request.key, w.request.bytes[..w.request.size]) {
            d::receive(model, t, 503, "");
        }
    }
}
fn publish(p: region_renderer::Packet) {
    var out: u8[>..] = [];
    format(out, "{\"kind\":", p.kind, ",\"owner\":\"", p.target.owner, "\",\"slot\":", p.target.slot, ",\"generation\":", p.target.generation, ",\"status\":", p.status, ",\"bytes\":[");
    for c, i in p.bytes[..p.size] { if i > 0 { out.push(','); } format(out, c as i32); }
    out.append("]}"); task_host_result(out);
}
fn stats() {
    var out: u8[>..] = []; format(out, "{\"kind\":7,\"items\":", model.runtime.items, ",\"bytes\":", model.runtime.bytes,
           ",\"io\":", model.runtime.io_count, ",\"peakIo\":", model.runtime.peak_io, ",\"peakItems\":", model.runtime.peak_items,
           ",\"peakBytes\":", model.runtime.peak_bytes, ",\"blocked\":", model.runtime.blocked, ",\"closed\":", model.view.closed, "}");
    task_host_result(out);
}
export fn pull(limit: i32) -> i32 {
    if closed || !started || limit < 0 || limit > 256 { return 0; } var count: i32 = 0;
    while count < limit {
        d::pump(model); let p, ok = region_renderer::next(model.view, model.runtime, now); if !ok { break; }
        publish(p); count++;
    }
    if !model.runtime.active { d::dispose(model); }
    drain_io(); stats(); return count;
}
fn drive() { d::pump(model); drain_io(); if !paused { pull(128); } else { stats(); } }
export fn begin(mode: i32) -> bool {
    if closed || mode < 0 || mode > 4 { return false; }
    d::dispose(model); drain_io();
    model = d::begin(now, 50, if mode == 3 { 1 } else { 3 }, if mode == 1 || mode == 2 { mode } else { 0 });
    started = true; paused = mode == 4; drive(); return true;
}
export fn completed(owner: i64, slot: i32, generation: i64, store: i32, status: i32) -> bool {
    if closed { return false; }
    let t = q::Token { owner: owner, slot: slot, generation: generation, store: store };
    if !q::accepts(model.io.scope, t) { return false; }
    var body: u8[>..] = []; task_host_body(body);
    let ok = d::receive(model, t, status, body); drive(); return ok;
}
export fn advance(value: i64) -> bool {
    if closed || value < now { return false; } now = value;
    if started { d::advance(model, value); drive(); } return true;
}
export fn deadline() -> i64 {
    if closed || !started { return -1; }
    let io = q::deadline(model.io.scope); let render = if paused { -1 } else { region_renderer::deadline(model.view) };
    return if io < 0 { render } else if render < 0 { io } else { min(io, render) };
}
export fn status() -> i32 { if model.view.closed { 2 } else { 1 } }
export fn queued() -> i32 { model.runtime.items }
export fn buffered_bytes() -> i32 { model.runtime.bytes }
export fn active_io() -> i32 { model.runtime.io_count }
export fn dispose() { if !closed { closed = true; d::dispose(model); drain_io(); } }
fn main() {}
