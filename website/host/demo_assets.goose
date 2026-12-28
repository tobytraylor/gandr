// Shared demo assets belong to the current host, not a prototype application.
namespace demo_assets;
import std;
import os;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var css:     u8[>..] = [];
var runtime: u8[>..] = [];
var memory:  u8[>..] = [];
var floats:  u8[>..] = [];
var math:    u8[>..] = [];
fn load_assets() {
    assert(read_file("website/host/demo-assets/customer.css", css));
    assert(read_file("packages/browser/vendor/runtime.js", runtime));
    assert(read_file("packages/browser/vendor/memory.js", memory));
    assert(read_file("packages/browser/vendor/float.js", floats));
    assert(read_file("packages/browser/vendor/math.js", math));
}
fn handle(id: i64, path: const u8[:]) -> bool {
    if path == "/customer.css" { r_reply_type(id, 200, 4, css); return true; }
    if path == "/vendor/runtime.js" { r_reply_type(id, 200, 2, runtime); return true; }
    if path == "/vendor/memory.js" { r_reply_type(id, 200, 2, memory); return true; }
    if path == "/vendor/float.js" { r_reply_type(id, 200, 2, floats); return true; }
    if path == "/vendor/math.js" { r_reply_type(id, 200, 2, math); return true; }
    return false;
}
