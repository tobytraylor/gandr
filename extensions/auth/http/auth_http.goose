// B169 first HTTP adapter slice. Transport owns request metadata and cookies;
// this module owns authentication policy and the server-only provider state.
namespace auth_http;
import std;
import auth from "../server";
import email_provider from "../providers/email";
import session_model from "../model";
import async_tasks from "../../../packages/runtime/tasks";
import async_tasks.async_values;
namespace av = async_values;
namespace p = auth_email; namespace q = async_tasks;
extern fn r_request_method(id: i64, out: u8[>..]&) -> bool;
extern fn r_request_body(id: i64, out: u8[>..]&) -> bool;
extern fn r_request_headers_valid(id: i64) -> bool;
extern fn r_request_alive(id: i64) -> bool;
extern fn r_request_header(id: i64, name: const u8[:], out: u8[>..]&) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_reply_cookie(id: i64, status: i32, body: const u8[:], cookie: const u8[:]) -> bool;
extern fn r_reply_clear_cookie(id: i64, status: i32, body: const u8[:]) -> bool;
const CSRF: const u8[:] = "1";
struct Frame { id: i64 = 0, task: q::Task<p::Result> = q::Task<p::Result> {}, kind: i32 = 0 }
var provider:    p::Provider;
var frames:      Frame[64];
var initialized: bool = false;
fn initialize() { if !initialized { provider = p::create(); initialized = true; } }
fn rmethod(id: i64) -> u8[>..] { var out: u8[>..] = []; r_request_method(id, out); return out; }
fn reply(id: i64, status: i32, body: const u8[:], cookie: const u8[:] = "") { if cookie.len > 0 { r_reply_cookie(id, status, body, cookie); } else { r_reply_type(id, status, 0, body); } }
fn slot(id: i64) -> i64 { return id % 64; }
fn token_cookie(out: u8[>..]&, token: const auth::Token&) {
    // The transport validates this value and appends the fixed security
    // attributes. Passing attributes here would be rejected as header injection.
    out.append("gandr_session="); out.append(auth::token_hex(token));
}
fn cookie_token(raw: const u8[:]) -> auth::Token, bool {
    var found = false; var token = auth::Token {}; var start: i64 = 0;
    for end in raw.len + 1 {
        if end < raw.len && raw[end] != ';' { continue; }
        var part = raw[start..end]; while part.len > 0 && part[0] == ' ' { part = part[1..]; }
        if starts_with(part, "gandr_session=") {
            if found { return auth::Token {}, false; }
            let parsed = auth::parse_token(part["gandr_session=".len..]);
            match parsed { Valid value => { token = value.token; found = true; }, Invalid => { return auth::Token {}, false; } }
        }
        start = end + 1;
    }
    return token, found;
}
fn csrf_ok(id: i64, port: i32, action: bool = false) -> bool {
    var marker: u8[>..] = []; var host: u8[>..] = []; var origin: u8[>..] = []; var site: u8[>..] = [];
    if rmethod(id) != "POST" || !r_request_header(id, if action { "X-GSX-RPC" } else { "X-Gandr-Auth" }, marker) || marker != "1" { return false; }
    if !r_request_header(id, "Host", host) || (host != str("127.0.0.1:", port) && host != str("localhost:", port)) { return false; }
    if !r_request_header(id, "Origin", origin) || origin != str("http://", host) { return false; }
    if r_request_header(id, "Sec-Fetch-Site", site) && site != "same-origin" { return false; }
    var content: u8[>..] = [];
    return r_request_header(id, "Content-Type", content) && content == "application/octet-stream";
}
// Reuse the canonical strict byte-counted UTF-8 codec, including punctuation.
fn parse_credentials(id: i64, email: u8[>..]&, password: u8[>..]&) -> bool {
    var body: u8[>..] = [];
    if !r_request_body(id, body) || body.len < 6 || body[..6] != "GSXA1\n" { return false; }
    var reader = av::Reader { at: 6 };
    let e = av::string(reader, body); let pword = av::string(reader, body);
    if !reader.ok || reader.at != body.len { return false; }
    email.append(av::view(e)); password.append(av::view(pword)); return true;
}
fn release_dead(id: i64, task: q::Task<p::Result>) {
    p::cancel(provider, task);
    if p::read(provider, task).status != q::PENDING { q::release(provider.scope, provider.results, task); }
    frames[slot(id)] = Frame {};
}
fn publish(id: i64, task: q::Task<p::Result>, kind: i32) -> bool {
    if !r_request_alive(id) { release_dead(id, task); return true; }
    let result = p::read(provider, task); if result.status == q::PENDING { return false; }
    if result.status != q::SUCCEEDED || result.value.status == p::Status.Unavailable { reply(id, 503, "authentication worker unavailable"); q::release(provider.scope, provider.results, task); frames[slot(id)] = Frame {}; return true; }
    if kind == 1 { if result.value.status == p::Status.Registered { reply(id, 201, "account enrolled"); } else if result.value.status == p::Status.AccountUnavailable { reply(id, 409, "account unavailable"); } else { reply(id, 400, "invalid account"); } }
    else if kind == 2 { if result.value.status == p::Status.SignedIn { var cookie: u8[>..] = []; token_cookie(cookie, result.value.ticket.token); reply(id, 200, "signed in", cookie); } else { reply(id, 401, "invalid credentials"); } }
    else if kind == 4 { if result.value.status == p::Status.SignedIn { var cookie: u8[>..] = []; token_cookie(cookie, result.value.ticket.token); var body: u8[>..] = []; format(body, result.value.user.id); r_reply_cookie(id, 200, body, cookie); } else { reply(id, 200, "-1"); } }
    else if kind == 5 { reply(id, 200, if result.value.status == p::Status.Registered { "-2" } else { "-1" }); }
    q::release(provider.scope, provider.results, task); frames[slot(id)] = Frame {}; return true;
}
// Caller-decoded generated actions use one scalar result convention: -2 means
// enrollment, -1 rejection/anonymous, 0 sign-out, and a positive user id is
// an authenticated result. Tickets remain only in the server cookie.
fn handle_action(id: i64, port: i32, kind: i32, email: const u8[:], password: const u8[:]) -> bool {
    if !initialized { return false; }
    poll();
    if !csrf_ok(id, port, true) { reply(id, 403, "origin or request policy rejected"); return true; }
    if kind == 3 { let value = user_id(id); var body: u8[>..] = []; format(body, value); reply(id, 200, body); return true; }
    if kind == 4 { if !csrf_ok(id, port, true) { reply(id, 403, "origin or request policy rejected"); return true; } var raw: u8[>..] = []; r_request_header(id, "Cookie", raw); let token, ok = cookie_token(raw); if ok { p::sign_out(provider, token); } r_reply_clear_cookie(id, 200, "0"); return true; }
    if kind != 1 && kind != 2 { return false; }
    if !csrf_ok(id, port, true) { reply(id, 403, "origin or request policy rejected"); return true; }
    let index = slot(id); if frames[index].id != 0 { reply(id, 503, "authentication admission full"); return true; }
    let task = if kind == 1 { p::sign_up_email(provider, email, password) } else { p::sign_in_email(provider, email, password, clock_ns() / 1000000000, 3600) };
    if task.admission.kind != 0 { reply(id, 503, "authentication admission full"); return true; }
    frames[index] = Frame { id: id, task: task, kind: if kind == 1 { 5 } else { 4 } };
    let result = p::read(provider, task); if result.status == q::PENDING { return true; }
    if result.status != q::SUCCEEDED { q::release(provider.scope, provider.results, task); frames[index] = Frame {}; reply(id, 503, "authentication worker unavailable"); return true; }
    if kind == 1 { reply(id, 200, if result.value.status == p::Status.Registered { "-2" } else { "-1" }); }
    else if result.value.status == p::Status.SignedIn { var cookie: u8[>..] = []; token_cookie(cookie, result.value.ticket.token); var body: u8[>..] = []; format(body, result.value.user.id); r_reply_cookie(id, 200, body, cookie); }
    else { reply(id, 200, "-1"); }
    q::release(provider.scope, provider.results, task); frames[index] = Frame {}; return true;
}
fn user_id(id: i64) -> i64 { var raw: u8[>..] = []; r_request_header(id, "Cookie", raw); let token, ok = cookie_token(raw); if !ok { return 0; } let current = p::get_session(provider, token, clock_ns() / 1000000000); match current { SignedIn value => { return value.session.user.id; }, _ => { return 0; } } }
// Compiler-generated RequestContext admission hook. It validates the live
// request and same-origin action policy before a protected server body runs.
fn context_valid(id: i64, port: i32) -> bool { return r_request_alive(id) && csrf_ok(id, port, true); }
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if !initialized { return false; }
    poll();
    if path == "/_gandr/auth/signup" || path == "/_gandr/auth/signin" { if !csrf_ok(id, port) { reply(id, 403, "origin or request policy rejected"); return true; } let index = slot(id); if frames[index].id != 0 { reply(id, 503, "authentication admission full"); return true; } var email: u8[>..] = []; var password: u8[>..] = []; if !parse_credentials(id, email, password) { reply(id, 400, "invalid credential fields"); return true; } let task = if path == "/_gandr/auth/signup" { p::sign_up_email(provider, email, password) } else { p::sign_in_email(provider, email, password, clock_ns() / 1000000000, 3600) }; if task.admission.kind != 0 { reply(id, 503, "authentication admission full"); return true; } frames[index] = Frame { id: id, task: task, kind: if path == "/_gandr/auth/signup" { 1 } else { 2 } }; publish(id, task, frames[index].kind); return true; }
    if path == "/_gandr/auth/session" { if rmethod(id) != "GET" { reply(id, 405, "method not allowed"); return true; } var raw: u8[>..] = []; r_request_header(id, "Cookie", raw); let token, ok = cookie_token(raw); if !ok || !auth_model::signed_in(p::get_session(provider, token, clock_ns() / 1000000000)) { reply(id, 200, "signed out"); } else { reply(id, 200, "signed in"); } return true; }
    if path == "/_gandr/auth/signout" { if !csrf_ok(id, port) { reply(id, 403, "origin or request policy rejected"); return true; } var raw: u8[>..] = []; r_request_header(id, "Cookie", raw); let token, ok = cookie_token(raw); if ok { p::sign_out(provider, token); } r_reply_clear_cookie(id, 200, "signed out"); return true; }
    if path == "/_gandr/auth/protected" { if rmethod(id) != "GET" { reply(id, 405, "method not allowed"); return true; } var raw: u8[>..] = []; r_request_header(id, "Cookie", raw); let token, ok = cookie_token(raw); if !ok || !auth_model::signed_in(p::get_session(provider, token, clock_ns() / 1000000000)) { reply(id, 401, "authentication required"); } else { reply(id, 200, "protected user session"); } return true; }
    return false;
}
fn poll() { for f, i in frames { if f.id != 0 && !r_request_alive(f.id) { release_dead(f.id, f.task); } } p::service(provider); for f, i in frames { if f.id != 0 { publish(f.id, f.task, f.kind); } } }
fn closed(id: i64) { let index = slot(id); if frames[index].id == id { release_dead(id, frames[index].task); } }
fn shutdown() { if initialized { p::close(provider); initialized = false; } }

fn read_context_valid(id: i64, port: i32) -> bool {
    if !r_request_alive(id) || !r_request_headers_valid(id) || rmethod(id) != "GET" { return false; }
    var host: u8[>..] = []; var origin: u8[>..] = []; var site: u8[>..] = [];
    if !r_request_header(id, "Host", host) || (host != str("127.0.0.1:", port) && host != str("localhost:", port)) { return false; }
    if r_request_header(id, "Origin", origin) && origin != str("http://", host) { return false; }
    if r_request_header(id, "Sec-Fetch-Site", site) && site != "same-origin" && site != "none" { return false; }
    return true;
}
