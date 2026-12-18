// Native asset host for the browser-only application. Application state is Wasm.
namespace todo_server;
import std;
import os;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var html:    u8[>..] = []; var wasm: u8[>..] = []; var css: u8[>..] = [];
var loader:  u8[>..] = []; var bridge: u8[>..] = []; var capabilities: u8[>..] = [];
var icon:    u8[>..] = [];
var runtime: u8[>..] = []; var memory: u8[>..] = []; var floats: u8[>..] = []; var math: u8[>..] = [];
fn load_assets() {
    var raw: u8[>..] = []; assert(read_file("build/apps/todo/index.html", raw));
    let marker = "<base target=\"_top\">"; let at = find(raw, marker); assert(at >= 0);
    html.append(raw[..at]); html.append("<base href=\"/apps/todo/\" target=\"_top\">"); html.append(raw[at + marker.len..]);
    assert(read_file("build/apps/todo/app.wasm", wasm)); assert(wasm.len <= 1024 * 1024);
    assert(read_file("build/apps/todo/style.css", css));
    assert(read_file("build/apps/todo/logo.png", icon));
    assert(read_file("build/apps/todo/loader.js", loader));
    assert(read_file("build/apps/todo/collection-bridge.js", bridge));
    assert(read_file("build/apps/todo/collection-capabilities.js", capabilities));
    assert(read_file("build/apps/todo/vendor/runtime.js", runtime));
    assert(read_file("build/apps/todo/vendor/memory.js", memory));
    assert(read_file("build/apps/todo/vendor/float.js", floats));
    assert(read_file("build/apps/todo/vendor/math.js", math));
}
fn reply(id: i64, mime: i32, body: const u8[:]) -> bool {
    if !r_reply_type(id, 200, mime, body) { r_reply_type(id, 500, 0, "Todo asset exceeds server capacity"); }
    return true;
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/apps/todo" || path == "/apps/todo/" { return reply(id, 1, html); }
    if path == "/apps/todo/app.wasm" { return reply(id, 3, wasm); }
    if path == "/apps/todo/style.css" { return reply(id, 4, css); }
    if path == "/apps/todo/logo.png" { return reply(id, 7, icon); }
    if path == "/apps/todo/loader.js" { return reply(id, 2, loader); }
    if path == "/apps/todo/collection-bridge.js" { return reply(id, 2, bridge); }
    if path == "/apps/todo/collection-capabilities.js" { return reply(id, 2, capabilities); }
    if path == "/apps/todo/vendor/runtime.js" { return reply(id, 2, runtime); }
    if path == "/apps/todo/vendor/memory.js" { return reply(id, 2, memory); }
    if path == "/apps/todo/vendor/float.js" { return reply(id, 2, floats); }
    if path == "/apps/todo/vendor/math.js" { return reply(id, 2, math); }
    return false;
}
