namespace compiled_async_server;
import std;
import os;
import compiled_async;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
namespace q = async_tasks; namespace model = compiled_async;
extern fn r_now() -> i64;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame { id: i64 = 0, port: i32 = 0, model: model::Program = model::empty(), next: i32 = 1, continuation_pending: bool = false, continuation_owner: i64 = 0, bindings: Binding[64] = [Binding {}; 64] }
struct Input { id: i64 = 0, value: i64 = 0 }
var requests: Frame[16]; var inputs: Input[128]; var html: u8[>..] = []; var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("website/host/demo-assets/compiled-async.html", html)); assert(read_file("build/public/compiled-async.wasm", wasm)); }
fn drain(f: Frame&) {
    loop {
        let w, ok = q::take_work(f.model.scope); if !ok { break; }
        if w.kind == q::CANCEL_SCOPE {
            for i in 64 { if f.bindings[i].tag != 0 { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
            r_cancel(f.id, -1); r_cancel(f.id, -2); f.continuation_pending = false; f.continuation_owner = 0;
        } else if w.kind == q::CANCEL {
            for i in 64 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, w.ticket) { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if w.kind == q::CONTINUE {
            if !f.continuation_pending { f.continuation_pending = true; f.continuation_owner = f.model.scope.owner; if !r_timer(f.id, -2, 0) { f.continuation_pending = false; f.continuation_owner = 0; q::dispose(f.model.scope); f.model.outcome = q::Outcome<i64> { status: q::FAILED, error: q::Error { kind: q::CAPACITY }, value: 0 }; } }
        } else {
            let tag = f.next; f.next++;
            if w.request.operation != 1 || tag <= 0 || tag >= 0x7fffffff || f.bindings[tag % 64].tag != 0 {
                q::reject(f.model.scope, w.ticket, q::Error { kind: q::CAPACITY }); model::service(f.model); continue;
            }
            f.bindings[tag % 64] = Binding { tag: tag, ticket: w.ticket };
            if !r_get(f.id, tag, f.port, w.request.bytes[..w.request.size]) {
                f.bindings[tag % 64] = Binding {}; q::reject(f.model.scope, w.ticket, q::Error { kind: q::TRANSPORT, code: 503 }); model::service(f.model);
            }
        }
    }
}
fn publish(f: Frame&) {
    drain(f); r_cancel(f.id, -1);
    if f.model.outcome.status == q::PENDING {
        let due = q::deadline(f.model.scope);
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { model::dispose(f.model); drain(f); r_reply_type(f.id, 503, 0, "async deadline admission failed"); }
        return;
    }
    var body: u8[>..] = []; model::render(body, f.model);
    r_reply_type(f.id, if f.model.outcome.status == q::SUCCEEDED { 200 } else if f.model.outcome.status == q::TIMED_OUT { 504 } else { 502 }, 6, body);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/compiled-async" { r_reply_type(id, 200, 1, html); return true; }
    if path == "/compiled-async.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    let input = "/compiled-async/input/"; let run = "/compiled-async/run/";
    if starts_with(path, input) {
        let value, ok = parse_int(path[input.len..]);
        if !ok || value < 0 || value > 1000000 { r_reply_type(id, 500, 0, "input failed"); return true; }
        let slot = id % 128;
        if inputs[slot].id != 0 { r_reply_type(id, 503, 0, "input admission full"); return true; }
        inputs[slot] = Input { id: id, value: value };
        if !r_timer(id, 1000, if value % 2 == 0 { 100 } else { 180 }) { inputs[slot] = Input {}; r_reply_type(id, 503, 0, "input timer full"); }
        return true;
    }
    if !starts_with(path, run) { return false; }
    let argument, ok = parse_int(path[run.len..]); if !ok || argument < -1000000 || argument > 1000000 { r_reply_type(id, 400, 0, "invalid async argument"); return true; }
    let slot = id % 16; if requests[slot].id != 0 { r_reply_type(id, 503, 0, "async frame admission full"); return true; }
    requests[slot] = Frame { id: id, port: port, model: model::begin(argument, r_now()) }; publish(requests[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let input = id % 128;
    if inputs[input].id == id {
        var result: u8[>..] = []; format(result, inputs[input].value); r_reply_type(id, 200, 0, result); return true;
    }
    let slot = id % 16; if requests[slot].id != id { return false; }
    model::advance(requests[slot].model, r_now());
    if tag == -2 {
        if requests[slot].continuation_pending && requests[slot].continuation_owner == requests[slot].model.scope.owner {
            requests[slot].continuation_pending = false; model::continue_work(requests[slot].model);
        }
    } else if tag > 0 {
        let binding = requests[slot].bindings[tag % 64];
        if binding.tag == tag { requests[slot].bindings[tag % 64] = Binding {}; model::complete(requests[slot].model, binding.ticket, status, body); }
    }
    publish(requests[slot]); return true;
}
fn closed(id: i64) {
    if inputs[id % 128].id == id { inputs[id % 128] = Input {}; }
    let slot = id % 16; if requests[slot].id != id { return; }
    model::dispose(requests[slot].model); drain(requests[slot]); requests[slot] = Frame {};
}
