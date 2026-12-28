namespace task_server;
import std;
import os;
import async_tasks;
import job_model;
namespace q = async_tasks;
extern fn r_now() -> i64;
extern fn r_cancel(id: i64, token: i32) -> bool;
extern fn r_get(id: i64, token: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, token: i32, delay: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame {
    id:       i64 = 0, port: i32 = 0, model: job_model::Model = job_model::empty(),
    next_tag: i32 = 1, bindings: Binding[64] = [Binding {}; 64],
}
var frames: Frame[128];
var html:   u8[>..] = []; var wasm: u8[>..] = []; var bridge: u8[>..] = [];
fn load_assets() {
    assert(read_file("website/host/demo-assets/tasks.html", html));
    assert(read_file("build/public/tasks.wasm", wasm));
    assert(read_file("packages/browser/task-bridge.js", bridge));
}
fn drain(f: Frame&) {
    loop {
        let w, ok = q::take_work(f.model.scope); if !ok { break; }
        if w.kind == q::CANCEL_SCOPE {
            for i in 64 { if f.bindings[i].tag != 0 { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
            r_cancel(f.id, -1);
        } else if w.kind == q::CANCEL {
            for i in 64 {
                if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, w.ticket) {
                    r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {};
                }
            }
        } else {
            if w.request.operation != 1 || f.next_tag >= 0x7fffffff {
                q::reject(f.model.scope, w.ticket, q::Error { kind: q::TRANSPORT, code: 503 }); continue;
            }
            let tag = f.next_tag; f.next_tag++;
            if f.bindings[tag % 64].tag != 0 {
                q::reject(f.model.scope, w.ticket, q::Error { kind: q::CAPACITY }); continue;
            }
            f.bindings[tag % 64] = Binding { tag: tag, ticket: w.ticket };
            if !r_get(f.id, tag, f.port, w.request.bytes[..w.request.size]) {
                f.bindings[tag % 64] = Binding {};
                q::reject(f.model.scope, w.ticket, q::Error { kind: q::TRANSPORT, code: 503 });
            }
        }
    }
}
fn publish(f: Frame&) {
    drain(f);
    let result = job_model::result(f.model);
    r_cancel(f.id, -1);
    if result.status == q::PENDING {
        let due = q::observe(f.model.scope).deadline;
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) {
            q::cancel(f.model.scope, f.model.group); publish_failure(f); return;
        }
        return;
    }
    var out: u8[>..] = []; job_model::render(out, f.model);
    q::dispose(f.model.scope); drain(f);
    r_reply_type(f.id, if result.status == q::TIMED_OUT { 504 } else if result.status == q::SUCCEEDED { 200 } else { 502 }, 6, out);
}
fn publish_failure(f: Frame&) {
    q::dispose(f.model.scope); drain(f); r_reply_type(f.id, 503, 0, "task timer admission failed");
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/typed-tasks" { r_reply_type(id, 200, 1, html); return true; }
    if path == "/tasks.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/task-bridge.js" { r_reply_type(id, 200, 2, bridge); return true; }
    if path != "/typed-tasks/join" && path != "/typed-tasks/fail" && path != "/typed-tasks/deadline" && path != "/typed-tasks/collect" && path != "/typed-tasks/decode" { return false; }
    let slot = id % 128;
    if frames[slot].id != 0 { r_reply_type(id, 503, 0, "task frame admission full"); return true; }
    let mode: i32 = if path == "/typed-tasks/fail" { 1 } else if path == "/typed-tasks/deadline" { 2 } else if path == "/typed-tasks/collect" { 3 } else if path == "/typed-tasks/decode" { 4 } else { 0 };
    frames[slot] = Frame { id: id, port: port, model: job_model::begin(mode, r_now()) };
    publish(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 128; if frames[slot].id != id { return false; }
    q::advance(frames[slot].model.scope, r_now());
    if tag > 0 {
        let binding = frames[slot].bindings[tag % 64];
        if binding.tag == tag {
            frames[slot].bindings[tag % 64] = Binding {};
            job_model::receive(frames[slot].model, binding.ticket, status, body);
        }
    }
    publish(frames[slot]); return true;
}
fn closed(id: i64) {
    let slot = id % 128; if frames[slot].id != id { return; }
    q::dispose(frames[slot].model.scope); drain(frames[slot]); frames[slot] = Frame {};
}
