namespace website_graphics;
import std;
import os;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var adapter:  u8[>..] = [];
var a0:       u8[>..] = [];
var a1:       u8[>..] = [];
var a2:       u8[>..] = [];
var a3:       u8[>..] = [];
var a4:       u8[>..] = [];
var a5:       u8[>..] = [];
var a6:       u8[>..] = [];
var a7:       u8[>..] = [];
var a8:       u8[>..] = [];
var a9:       u8[>..] = [];
var a10:      u8[>..] = [];
var a11:      u8[>..] = [];
var a12:      u8[>..] = [];
var a13:      u8[>..] = [];
var coherent: u8[>..] = [];
fn load_assets() {
    assert(read_file("website/public/site-graphics.js", adapter));
    assert(read_file("website/public/graphics/effects/reactivity.js", a0));
    assert(read_file("website/public/graphics/effects/reactivity-model.js", a1));
    assert(read_file("website/public/graphics/effects/reactivity-distant.js", a2));
    assert(read_file("website/public/graphics/effects/quantum-particles.js", a3));
    assert(read_file("website/public/graphics/shared/vendor/three.module.js", a4));
    assert(read_file("website/public/graphics/shared/vendor/three.core.js", a5));
    assert(read_file("website/public/graphics/shared/vendor/THREE-LICENSE", a6));
    assert(read_file("website/public/graphics/effects/request-arenas.js", a7));
    assert(read_file("website/public/graphics/effects/request-arenas-model.js", a8));
    assert(read_file("website/public/graphics/effects/agent-care.js", a9));
    assert(read_file("website/public/graphics/assets/agent-care.png", a10));
    assert(read_file("website/public/graphics/svg-illustration.js", a11));
    assert(read_file("build/public/graphics/effects/async-rendering.wasm", a12));
    assert(read_file("website/public/graphics/assets/async-rendering.png", a13));
    assert(read_file("build/public/graphics/effects/coherent-updates.wasm", coherent));
}
fn send(id: i64, mime: i32, path: const u8[:], captured: const u8[:]) {
    var watch: u8[>..] = []; var fresh: u8[>..] = [];
    if env("GANDR_WATCH", watch) && watch == "1" && read_file(path, fresh) {
        if !r_reply_type(id, 200, mime, fresh) { r_reply_type(id, 500, 0, "graphics asset exceeds server capacity"); }
        return;
    }
    if !r_reply_type(id, 200, mime, captured) { r_reply_type(id, 500, 0, "graphics asset exceeds server capacity"); }
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/site-graphics.js" { send(id, 2, "website/public/site-graphics.js", adapter); return true; }
    if path == "/graphics/effects/reactivity.js" { send(id, 2, "website/public/graphics/effects/reactivity.js", a0); return true; }
    if path == "/graphics/effects/reactivity-model.js" { send(id, 2, "website/public/graphics/effects/reactivity-model.js", a1); return true; }
    if path == "/graphics/effects/reactivity-distant.js" { send(id, 2, "website/public/graphics/effects/reactivity-distant.js", a2); return true; }
    if path == "/graphics/effects/quantum-particles.js" { send(id, 2, "website/public/graphics/effects/quantum-particles.js", a3); return true; }
    if path == "/graphics/shared/vendor/three.module.js" { send(id, 2, "website/public/graphics/shared/vendor/three.module.js", a4); return true; }
    if path == "/graphics/shared/vendor/three.core.js" { send(id, 2, "website/public/graphics/shared/vendor/three.core.js", a5); return true; }
    if path == "/graphics/shared/vendor/THREE-LICENSE" { send(id, 0, "website/public/graphics/shared/vendor/THREE-LICENSE", a6); return true; }
    if path == "/graphics/effects/request-arenas.js" { send(id, 2, "website/public/graphics/effects/request-arenas.js", a7); return true; }
    if path == "/graphics/effects/request-arenas-model.js" { send(id, 2, "website/public/graphics/effects/request-arenas-model.js", a8); return true; }
    if path == "/graphics/effects/agent-care.js" { send(id, 2, "website/public/graphics/effects/agent-care.js", a9); return true; }
    if path == "/graphics/assets/agent-care.png" { send(id, 7, "website/public/graphics/assets/agent-care.png", a10); return true; }
    if path == "/graphics/svg-illustration.js" { send(id, 2, "website/public/graphics/svg-illustration.js", a11); return true; }
    if path == "/graphics/effects/async-rendering.wasm" { send(id, 3, "build/public/graphics/effects/async-rendering.wasm", a12); return true; }
    if path == "/graphics/assets/async-rendering.png" { send(id, 7, "website/public/graphics/assets/async-rendering.png", a13); return true; }
    if path == "/graphics/effects/coherent-updates.wasm" { send(id, 3, "build/public/graphics/effects/coherent-updates.wasm", coherent); return true; }
    return false;
}
