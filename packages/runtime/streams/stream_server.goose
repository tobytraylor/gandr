namespace stream_server;
import std;
import os;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var html: u8[>..] = []; var wasm: u8[>..] = []; var clock: u8[>..] = [];
fn load_assets() {
    assert(read_file("website/host/demo-assets/streams.html", html));
    assert(read_file("build/public/streams.wasm", wasm));
    assert(read_file("packages/browser/stream-clock.js", clock));
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/streams" { r_reply_type(id, 200, 1, html); return true; }
    if path == "/streams.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/stream-clock.js" { r_reply_type(id, 200, 2, clock); return true; }
    return false;
}
