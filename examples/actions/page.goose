namespace action_model_page;
import std;
import base64;
import action_model;
import action_model_owner;
import action_model_support;
namespace model = action_model; namespace view = action_model_owner;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/server-actions.wasm", wasm)); }
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/server-actions.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path == "/server-actions/state" { var state: u8[>..] = []; action_model_support::state_html(state); r_reply_type(id, 200, 1, state); return true; }
    if path != "/server-actions" { return false; }
    var state: action_model::State[1] = [action_model::initial()]; assert(action_model::valid(state[0])); var out: u8[>..] = [];
    out.append("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Typed server action</title><link rel=\"stylesheet\" href=\"/customer.css\"></head><body><main><header><span id=\"solid-boot\">Server rendered</span></header><div id=\"solid-view\">");
    action_model::html(out, state[0]); out.append("</div><p>Native state is available at <a href=\"/server-actions/state\">/server-actions/state</a>.</p><p>Submitting invokes one explicit typed server action. SSR and resumption do not invoke it.</p></main><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"/server-actions.wasm\">"); base64::encode(out, state.to_bytes()); out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(id, 200, 1, out); return true;
}
