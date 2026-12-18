// Deterministic HTTP data service for the sample; not a database or auth layer.
namespace dashboard_backend;
import std;
import os;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Pending { id: i64 = 0, value: i64 = 0 }
var pending: Pending[128];
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/apps/dashboard/style.css" { var css: u8[>..] = []; assert(read_file("examples/apps/dashboard/style.css", css)); r_reply_type(id, 200, 4, css); return true; }
    let prefix = "/apps/dashboard/backend/";
    if !starts_with(path, prefix) { return false; }
    let value, ok = parse_int(path[prefix.len..]);
    if !ok || value < 0 || value > 1000000 { r_reply_type(id, 500, 0, "private demo backend detail"); return true; }
    let slot = id % 128; if pending[slot].id != 0 { r_reply_type(id, 503, 0, "backend admission full"); return true; }
    pending[slot] = Pending { id: id, value: value };
    if !r_timer(id, 1000, if value % 2 == 0 { 100 } else { 180 }) { pending[slot] = Pending {}; r_reply_type(id, 503, 0, "backend timer full"); }
    return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 128; if pending[slot].id != id || tag != 1000 { return false; }
    var text: u8[>..] = []; format(text, pending[slot].value); pending[slot] = Pending {}; r_reply_type(id, 200, 0, text); return true;
}
fn closed(id: i64) { if pending[id % 128].id == id { pending[id % 128] = Pending {}; } }
