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
