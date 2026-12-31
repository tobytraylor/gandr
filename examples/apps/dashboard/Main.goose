import http_policy from "../../../packages/server/native";
// Standalone sample host. Application data and rendering remain generated Goose.
import std;
import os;
import dashboard_model_rpc from "../../../build/apps/dashboard";
import dashboard_model_rpc.dashboard_model_page;
import Backend;
import async_tasks from "../../../packages/runtime/tasks";
extern fn r_start(port: i32, capacity: i32, deadline: i64, work_limit: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_status() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_finish() -> i32;
fn asset(id: i64, path: const u8[:]) -> bool {
    for name in ["solid-bridge.js", "task-bridge.js", "stream-clock.js", "vendor/runtime.js", "vendor/memory.js", "vendor/float.js", "vendor/math.js"] {
        var url: u8[>..] = []; format(url, "/", name);
        if path == url { var file: u8[>..] = []; format(file, "packages/browser/", name); var bytes: u8[>..] = []; assert(read_file(file, bytes)); r_reply_type(id, 200, 2, bytes); return true; }
    }
    if path == "/apps/dashboard/style.css" { var bytes: u8[>..] = []; assert(read_file("examples/apps/dashboard/style.css", bytes)); r_reply_type(id, 200, 4, bytes); return true; }
    return false;
}
fn main() {
    let argv = args(); let parsed, ok = parse_int(if argv.len > 1 { argv[1] } else { "5590" }); assert(ok && parsed >= 5575 && parsed <= 5599); let port = parsed as i32;
    dashboard_model_page::load_assets(); assert(r_start(port, 256, 1500, 16) == 0); print("Dashboard: http://localhost:", port, "/apps/dashboard/");
    var data: u8[>..] = [];
    loop { let kind = http_policy::next(); if kind == 0 { break; } let id = r_id(); data.clear(); r_data(data);
        if kind == 1 {
            if data == "/health" { r_reply_type(id, 200, 0, "ok"); }
            else if data == "/" { dashboard_model_page::handle(id, port, "/apps/dashboard/"); }
            else if dashboard_backend::handle(id, data) || dashboard_model_rpc::handle(id, port, data) || dashboard_model_page::handle(id, port, data) || asset(id, data) {}
            else { r_reply_type(id, 404, 0, "not found"); }
        } else if kind == 2 {
            if dashboard_backend::complete(id, r_token(), r_status(), data) || dashboard_model_rpc::complete(id, r_token(), r_status(), data) || dashboard_model_page::complete(id, r_token(), r_status(), data) {}
        } else if kind == 3 { dashboard_backend::closed(id); dashboard_model_rpc::closed(id); dashboard_model_page::closed(id); }
    }
    assert(r_finish() == 0);
}
