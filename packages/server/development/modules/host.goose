import http_policy from "../../native";
// Isolated B333 host: two fixed routes, explicit local candidate reload.
// This is not yet the installed builder/watch path or a production server.
import std;
import os;
import sha256 from "../../../compiler";
extern fn gm_load(path: const u8[:], identity: const u8[:], schema: i64) -> i32;
extern fn gm_start(slot: i32, id: i64, value: i64, delayed: bool) -> bool;
extern fn gm_phase(slot: i32, id: i64) -> i32;
extern fn gm_packet(slot: i32, id: i64, destination: u8[:]) -> i64;
extern fn gm_ack(slot: i32, id: i64) -> bool;
extern fn gm_complete(slot: i32, id: i64) -> bool;
extern fn gm_close(slot: i32, id: i64) -> bool;
extern fn gm_loaded() -> i32;
extern fn gm_shutdown();
extern fn r_start(port: i32, capacity: i32, deadline_ms: i64, work_limit: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_status() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_finish() -> i32;
extern fn r_timer(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_cancel(id: i64, token: i32) -> bool;
extern fn r_stream_begin(id: i64, status: i32, mime: i32) -> i32;
extern fn r_stream_write(id: i64, body: const u8[:]) -> i32;
extern fn r_stream_end(id: i64) -> i32;
extern fn r_stream_abort(id: i64) -> bool;
struct Module { directory: u8[66] = [0; 66], identity: u8[64] = [0; 64], wasm: u8[64] = [0; 64] }
struct Request { id: i64 = 0, module: i32 = 0, begun: bool = false, timer: bool = false, ending: bool = false }
var modules:  Module[16]  = [Module {}; 16];
var current:  i32[2]      = [0; 2];
var requests: Request[32] = [Request {}; 32];
var packet:   u8[16384]   = [0; 16384];
fn hex(value: const u8[:]) -> bool {
    if value.len != 64 { return false; }
    for c in value { if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) { return false; } }
    return true;
}
fn bounded(path: const u8[:], out: u8[>..]&, limit: i64) -> bool {
    return read_file(path, 0, limit + 1, out) >= 0 && out.len <= limit;
}
fn reload(route: i64) -> bool {
    let name = if route == 0 { "a" } else { "b" };
    var pointer: u8[>..] = [];
    if !bounded(str(name, ".current"), pointer, 66) || pointer.len != 66 || pointer[0] != name[0] || pointer[1] != '-' || !hex(pointer[2..]) { return false; }
    let old = current[route];
    if old > 0 && modules[old - 1].directory == pointer { return true; }
    let directory = str("modules/", pointer);
    var raw: u8[>..] = [];
    if !bounded(str(directory, "/publication"), raw, 512) { return false; }
    let fields = split(raw, '\n'); if fields.len != 4 || !hex(fields[0]) || !hex(fields[2]) || !hex(fields[3]) { return false; }
    let schema, valid = parse_int(fields[1]); if !valid { return false; }
    var native: u8[>..] = []; var wasm: u8[>..] = [];
    if !bounded(str(directory, "/module.so"), native, 4194304) || sha256::hex(native) != fields[3] { return false; }
    if !bounded(str(directory, "/client.wasm"), wasm, 1048576) || sha256::hex(wasm) != fields[2] { return false; }
    let slot = gm_load(str("./", directory, "/module.so"), fields[0], schema);
    if slot <= 0 { return false; }
    assert(slot <= 16);
    for c, i in pointer { modules[slot - 1].directory[i] = c; }
    for c, i in fields[0] { modules[slot - 1].identity[i] = c; }
    for c, i in fields[2] { modules[slot - 1].wasm[i] = c; }
    // No event-loop yield occurs during validation/load/publication.
    current[route] = slot; return true;
}
fn close_request(index: i64) {
    let request = requests[index]; if request.id == 0 { return; }
    if request.timer { r_cancel(request.id, 1); }
    assert(gm_close(request.module, request.id)); requests[index] = Request {};
}
fn pump(index: i64) {
    let request = requests[index]; if request.id == 0 || request.ending { return; }
    if !request.begun {
        let result = r_stream_begin(request.id, 200, 1);
        if result < 0 { r_stream_abort(request.id); close_request(index); }
        else if result > 0 { requests[index].begun = true; }
        return;
    }
    let phase = gm_phase(request.module, request.id);
    if phase == 1 {
        let size = gm_packet(request.module, request.id, packet);
        if size <= 0 { r_stream_abort(request.id); close_request(index); return; }
        let result = r_stream_write(request.id, packet[..size]);
        if result < 0 { r_stream_abort(request.id); close_request(index); return; }
        if result == 0 { return; } // Module retains its unacknowledged packet.
        assert(gm_ack(request.module, request.id));
        if gm_phase(request.module, request.id) == 2 {
            if !r_timer(request.id, 1, 3000) { r_stream_abort(request.id); close_request(index); return; }
            requests[index].timer = true;
        }
    } else if phase == 3 {
        let result = r_stream_end(request.id);
        if result < 0 { r_stream_abort(request.id); close_request(index); }
        else if result > 0 { requests[index].ending = true; }
    }
}
fn reply(id: i64, status: i32, mime: i32, body: const u8[:]) { assert(r_reply_type(id, status, mime, body)); }
fn request(id: i64, target: const u8[:]) {
    if target == "/__reload/a" || target == "/__reload/b" {
        let route = if target == "/__reload/a" { 0 } else { 1 };
        let ok = reload(route); reply(id, if ok { 200 } else { 409 }, 0, if ok { "published" } else { "retained previous module" }); return;
    }
    if target == "/__status" { reply(id, 200, 0, str("loaded=", gm_loaded(), " a=", current[0], " b=", current[1])); return; }
    if starts_with(target, "/_modules/") {
        let identity = target[10..];
        if hex(identity) {
            for module in modules {
                if module.identity != identity { continue; }
                var bytes: u8[>..] = [];
                if bounded(str("modules/", module.directory, "/client.wasm"), bytes, 1048576) && sha256::hex(bytes) == module.wasm { reply(id, 200, 3, bytes); return; }
            }
        }
        reply(id, 404, 0, "unknown module"); return;
    }
    let path, query, has_query = split_once(target, '?');
    let route = if path == "/a" || path == "/stream/a" { 0 } else { if path == "/b" || path == "/stream/b" { 1 } else { -1 } };
    if route < 0 { reply(id, 404, 0, "unknown route"); return; }
    var value: i64 = 1;
    if has_query {
        if !starts_with(query, "n=") { reply(id, 400, 0, "expected n"); return; }
        let parsed, ok = parse_int(query[2..]); if !ok || parsed < 0 || parsed > 1000000 { reply(id, 400, 0, "invalid n"); return; } value = parsed;
    }
    let slot = current[route]; let streamed = starts_with(path, "/stream/");
    if !gm_start(slot, id, value, streamed) { reply(id, 503, 0, "module capacity"); return; }
    if !streamed {
        let size = gm_packet(slot, id, packet);
        if size > 0 { reply(id, 200, 1, packet[..size]); } else { reply(id, 500, 0, "invalid packet"); }
        assert(gm_close(slot, id)); return;
    }
    for index in 32 {
        if requests[index].id != 0 { continue; }
        requests[index] = Request { id: id, module: slot }; pump(index); return;
    }
    assert(gm_close(slot, id)); reply(id, 503, 0, "host capacity");
}
fn main() {
    assert(reload(0) && reload(1));
    assert(r_start(5590, 64, 10000, 1) == 0);
    print("B333 isolated module host on http://127.0.0.1:5590");
    var data: u8[>..] = [];
    loop {
        let event = http_policy::next(); if event == 0 { break; }
        let id = r_id();
        if event == 1 { data.clear(); r_data(data); request(id, data); continue; }
        for index in 32 {
            if requests[index].id != id || id == 0 { continue; }
            if event == 3 { close_request(index); }
            else if event == 2 && r_token() == 1 {
                requests[index].timer = false;
                if r_status() != 200 || !gm_complete(requests[index].module, id) { r_stream_abort(id); close_request(index); }
                else { pump(index); }
            } else if event == 5 { pump(index); }
            break;
        }
    }
    for item, index in requests { if item.id != 0 { close_request(index); } }
    assert(r_finish() == 0); gm_shutdown();
    print("B333 reverse-order module shutdown complete");
}
