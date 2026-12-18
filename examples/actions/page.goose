// Native adapter composition is completed by the action build profile.
namespace action_model_page;
import std;
import action_model;
import action_model_owner;
namespace model = action_model; namespace view = action_model_owner;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/server-actions.wasm", wasm)); }
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/server-actions.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/server-actions" { return false; }
    r_reply_type(id, 200, 1, "server action adapter awaiting generated owner wiring"); return true;
}
