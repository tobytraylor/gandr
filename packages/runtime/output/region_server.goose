namespace region_server;
import std;
import os;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var html: u8[>..] = []; var wasm: u8[>..] = []; var bridge: u8[>..] = [];
fn load_assets() {
    assert(read_file("website/host/demo-assets/regions.html", html));
    assert(read_file("build/public/regions.wasm", wasm));
    assert(read_file("packages/browser/region-view.js", bridge));
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/regions" { r_reply_type(id, 200, 1, html); return true; }
    if path == "/regions.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/region-view.js" { r_reply_type(id, 200, 2, bridge); return true; }
    return false;
}
