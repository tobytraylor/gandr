// Application adapter: generated codecs stay canonical; native auth owns work.
namespace auth_app_dispatch;
import std;
import json;
import auth_app_rpc;
import auth_http;
import async_tasks.async_values;
namespace av = async_values;
struct Route { function: i32 = -1, kind: i32 = 0 }
var routes: Route[4];
fn operation(name: const u8[:]) -> i32 {
    if name == "register" { return 1; }
    if name == "signIn" { return 2; }
    if name == "loadProtected" { return 3; }
    if name == "signOut" { return 4; }
    return 0;
}
fn load_assets() {
    var bytes: u8[>..] = [];
    assert(read_file("build/auth-app/generated/server-functions.json", bytes));
    var nodes: json::Node[>..] = []; var text: u8[>..] = [];
    let root, error = json::parse(bytes, nodes, text); assert(error.len == 0);
    let functions = json::member(root, "functions"); assert(functions);
    var node = functions.first; var seen: i32 = 0;
    while node {
        let name, named = json::as_string(json::member(node, "name"));
        let url, addressed = json::as_string(json::member(node, "url"));
        let id, numbered = json::as_i64(json::member(node, "function"));
        assert(named && addressed && numbered && id >= 0 && id <= 0x7fffffff);
        let kind = operation(name); assert(kind > 0 && (seen & (1 << kind)) == 0);
        assert(auth_app_rpc::select(url) == id);
        assert(auth_app_rpc::arity(id as i32) == (if kind <= 2 { 2 } else { 0 }));
        routes[kind - 1] = Route { function: id as i32, kind: kind };
        seen |= 1 << kind; node .= node.next;
    }
    assert(seen == 30);
}
extern fn r_request_body(id: i64, out: u8[>..]&) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    let selected = auth_app_rpc::select(path); if selected < 0 { return false; }
    var kind: i32 = 0;
    for route in routes { if route.function == selected { kind = route.kind; } }
    assert(kind > 0);
    // Protected reads now use the compiler-generated RPC/context path. The
    // provider adapter continues to own sign-in, registration, and sign-out.
    if kind == 3 { return false; }
    var body: u8[>..] = [];
    if !r_request_body(id, body) { r_reply_type(id, 405, 0, "POST required"); return true; }
    let args, payloads, valid = auth_app_rpc::decode_owned(body, selected);
    if !valid { r_reply_type(id, 400, 0, "invalid auth action arguments"); return true; }
    var email = av::Text {}; var password = av::Text {};
    if kind <= 2 {
        email = av::get_text(payloads, args[0]);
        password = av::get_text(payloads, args[1]);
    }
    return auth_http::handle_action(id, port, kind, av::view(email), av::view(password));
}
