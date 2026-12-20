// Shared deterministic HTTP capabilities for the task/stream teaching examples.
namespace demo_sources;
import std;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Pending { id: i64 = 0, kind: i32 = 0 }
var pending: Pending[8192];
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/source/fail" { r_reply_type(id, 500, 0, "backend failure"); return true; }
    if path != "/source/a" && path != "/source/b" && path != "/source/hang" { return false; }
    let slot = id % 8192;
    if pending[slot].id != 0 { r_reply_type(id, 503, 0, "source admission full"); return true; }
    let kind: i32 = if path == "/source/a" { 1 } else if path == "/source/b" { 2 } else { 3 };
    pending[slot] = Pending { id: id, kind: kind };
    let delay: i64 = if kind == 1 { 300 } else if kind == 2 { 500 } else { 3000 };
    if !r_timer(id, 0, delay) { pending[slot] = Pending {}; r_reply_type(id, 503, 0, "timer capacity"); }
    return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 8192;
    if pending[slot].id != id || tag != 0 { return false; }
    r_reply_type(id, 200, 0, if pending[slot].kind == 1 { "17" } else { "25" });
    return true;
}
fn closed(id: i64) { if pending[id % 8192].id == id { pending[id % 8192] = Pending {}; } }
