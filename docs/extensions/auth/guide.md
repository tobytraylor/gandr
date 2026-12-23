---
title: "Authentication foundations / Extensions / Gandr"
description: "Native sessions, local password verification and a working authenticated application."
eyebrow: "OPTIONAL EXTENSION"
---

# Authentication foundations

A verified identity creates a session. A public session view is not proof of authority.

This guide documents an optional first-party package, not a required part of
the core platform. You can use another library or your own implementation.

## The native session starter

The optional package in `extensions/auth` supplies a bounded in-memory native
session store, opaque random tokens, creation/lookup/expiry/sign-out operations
and a separate public user/session model. Its API takes guidance from
[Better Auth](https://better-auth.com/docs/concepts/session-management).
It does not embed Better Auth, React or a TypeScript auth runtime.

Run `python3 extensions/auth/build.py` to execute the native example, or
`python3 extensions/auth/check.py` for focused lifecycle/type checks and the
separate public-model native/Wasm proof. The [session example](../../../extensions/auth/examples/Sessions.goose)
creates a session for a verified identity, looks up its public data, then signs
out. The output shows the transition from signed in to signed out.

## Verify local email/password credentials

The [native provider example](../../../extensions/auth/examples/email/EmailPassword.goose) enrolls an ephemeral
account, verifies its password using libsodium Argon2id on bounded libuv workers,
creates a session, rejects a wrong password and signs out. User ids are assigned
internally. No email is sent, and inbox ownership is not verified.

Run `python3 extensions/auth/check_email.py` for the actual flow and focused
ownership/cancellation checks. The provider returns canonical scope-owned tasks. Its
nonblocking service step publishes only still-owned work; its finish/close
helpers are blocking CLI conveniences. The CLI proof uses a standalone loop; the local application below attaches
the same worker capability to the actual HTTP reactor.

The current profile admits one operation per provider and two hashing jobs
globally. It uses explicit Argon2id 1.3, two passes and 64 MiB per job through
[libsodium's maintained password APIs](https://libsodium.gitbook.io/doc/password_hashing/default_phf).
Salts, encoded hashes and verification come from that library, not a Gandr
cryptographic implementation. Account/hash/session storage remains private and
process-memory. It is not a deployed login service or production account system.

## Verify identity before creating a session

The sessions-only example explicitly constructs an already-verified identity
fixture. Use the separate password-provider example for actual local credential
verification. Neither example supplies OAuth, passkeys or a deployed login service.
Only trusted backend code may call `auth::create_session` after a provider has
verified the identity. A submitted user id or email address is not that proof.

The native store returns typed creation outcomes. `auth::get_session` returns
SignedOut or SignedIn with public session/user data. Expired and unknown tokens
are rejected; `auth::sign_out` revokes the matching entry. Times come from
trusted server code. The example uses fixed test times to make output repeatable.

## Keep public data separate

The public model contains a user id and session timestamps. It has no bearer
token field. Browser code may use that model for display; protected backend
operations must recheck the authoritative server session and permissions.
The store and bearer tickets remain in the native module. The current package
does not add automatic compiler enforcement for all possible native imports.

## What is still missing

[Provider lifecycle](../../design/release-plan.md) now includes the native email/password
proof, while email verification/recovery, OAuth/OIDC and passkeys remain open. [Request/application integration](../../design/release-plan.md) tracks
cookies, origin/CSRF policy, authenticated server functions, protected pages and
reactive session updates. [Durable auth](../../design/release-plan.md) covers bounded
async storage, account/authorization policy and release review.

The current store is single-owner, single-threaded and process-memory. It is
not production authentication or a persistent account system.
Gandr's existing loopback RPC restrictions remain separate from authentication.


## A working local application

The [authenticated example](../../../examples/auth_app/AuthApp.gsx) uses the same GSX signals,
forms and generated actions as other Gandr examples. Enroll an ephemeral account,
sign in, load protected server data, reload the page and sign out. The matching
preview executes the actual source below.

<!-- gandr:example {"ref":"ExampleAuthApplicationPlayer"} -->

**`AuthApp.gsx`**

```gsx
// Input signals and a safe session projection; the server owns authority.
fn AuthApp() {
    signal email = "ada@example.test";
    signal password = "";
    signal user = 0;
    signal registered = 0;
    signal protected = 0;

    return (
        <main>
            <h1>Authenticated request</h1>
            <p>{
                user > 0 ? "The server session is active.": "Sign in to load protected data."
            }
            </p>
            <form onSubmit={() => user = signIn(email, password)}>
                <label>Email<input
                        type="email"
                        value={email}
                        required={true}
                        onInput={(event) => email = event.currentTarget.value}
                    />
                </label>
                <label>Password<input
                        type="password"
                        value={password}
                        required={true}
                        onInput={
                            (event) => password = event.currentTarget.value
                        }
                    />
                </label>
                <button
                    type="submit"
                    disabled={
                        isPending(user) || isPending(registered) || isPending(
                            protected
                        )
                    }
                >Sign in</button>
                <button
                    type="button"
                    onClick={() => registered = register(email, password)}
                    disabled={isPending(user) || isPending(registered)}
                >Create local account</button>
            </form>
            <p>Public user id: <strong>{user}</strong></p>
            <p>{
                registered == -2 ? "Local account created. You can sign in.": ""
            }
            </p>
            <p>Protected result: <strong>{user > 0 ? protected: 0}</strong></p>
            <button
                onClick={() => protected = loadProtected()}
                disabled={
                    user <= 0 || isPending(user) || isPending(protected)
                        || isPending(registered)
                }
            >Load protected data</button>
            <button
                onClick={() => user = signOut()}
                disabled={
                    user <= 0 || isPending(user) || isPending(protected)
                        || isPending(registered)
                }
            >Sign out</button>
        </main>
    );
}
```


**`Functions.gsx`**

```gsx
// Shared input is intentionally empty. Action pending flags are generated by
// the compiler for each server action target.
```


**`Server.gsx`**

```gsx
// The native HTTP adapter intercepts these action operations. The extern
// functions are private code-generation stubs and are never trusted for auth.
extern fn authSignIn(email: string, password: string) -> i64;
extern fn authRegister(email: string, password: string) -> i64;
extern fn authSignOut() -> i64;

server action fn signIn(email: string, password: string) -> i64 {
    return authSignIn(email, password);
}

server action fn register(email: string, password: string) -> i64 {
    return authRegister(email, password);
}

server action fn loadProtected(context: RequestContext) -> i64 {
    if context.authenticated { return context.user_id; }
    return 0;
}

server action fn signOut() -> i64 {
    return authSignOut();
}
```


**`Backend.goose`**

```goose
// Code-generation stubs only. The HTTP adapter owns the real provider and
// session lookup; these values are never accepted as authentication proof.
namespace auth_app_support;
import auth_http;
fn authSignIn(email: const u8[:], password: const u8[:]) -> i64 { abort("auth HTTP adapter was bypassed"); }
fn authRegister(email: const u8[:], password: const u8[:]) -> i64 { abort("auth HTTP adapter was bypassed"); }
fn context_user_id(id: i64) -> i64 { return auth_http::user_id(id); }
fn context_authenticated(id: i64) -> bool { return context_user_id(id) > 0; }
fn context_valid(id: i64, port: i32) -> bool { return auth_http::context_valid(id, port); }
fn authSignOut() -> i64 { abort("auth HTTP adapter was bypassed"); }
```


**`auth_app_dispatch.goose`**

```goose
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
```


**`page.goose.in`**

```text
namespace __SERVER_NAMESPACE__;
import std;
import base64;
import __MODEL_NAMESPACE__;
import __OWNER_NAMESPACE__;
import auth_app_support;
import auth_http;
import async_tasks;
namespace model = __MODEL_NAMESPACE__; namespace view = __OWNER_NAMESPACE__; namespace q = async_tasks;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/auth-app.wasm", wasm)); }
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/auth-app.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/auth-app" { return false; }
    var state: __MODEL_NAMESPACE__::State[1] = [__MODEL_NAMESPACE__::initial()]; state[0].v2 = auth_http::user_id(id); assert(__MODEL_NAMESPACE__::valid(state[0])); var out: u8[>..] = [];
    out.append("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Authenticated request</title><link rel=\"stylesheet\" href=\"/customer.css\"></head><body><main><header><span id=\"solid-boot\">Server rendered</span></header><div id=\"solid-view\">");
    __MODEL_NAMESPACE__::html(out, state[0]); out.append("</div><p>Identity comes from the verified server cookie. The private ticket stays in an HttpOnly development cookie. The password starts empty on SSR.</p></main><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"/auth-app.wasm\">"); base64::encode(out, state.to_bytes()); out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(id, 200, 1, out); return true;
}
```


**`../../extensions/auth/http/auth_http.goose`**

```goose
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
```


**`../../scripts/build-auth.py`**

```python
#!/usr/bin/env python3
"""Build the B169 authenticated application action profile."""
from pathlib import Path
import json
import hashlib
import subprocess
from example_profile import capture, finish, output_path

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
APP = ROOT / "examples/auth_app"


def build():
    before_raw, plan = capture(ROOT, "auth-application")
    generated = output_path(ROOT, plan, "out")
    out = generated.parent
    out.mkdir(parents=True, exist_ok=True)
    generated.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(APP / "AuthApp.gsx"), "--root", "AuthApp",
        "--actions", "--functions", str(APP / "Functions.gsx"),
        "--server-functions", str(APP / "Server.gsx"),
        "--support", str(APP / "Backend.goose"),
        "--namespace", "auth_app", "--out", str(generated),
    ], cwd=ROOT, check=True)
    template = (APP / "page.goose.in").read_text()
    for placeholder, replacement in [
        ("__SERVER_NAMESPACE__", "auth_app_page"),
        ("__MODEL_NAMESPACE__", "auth_app"),
        ("__OWNER_NAMESPACE__", "auth_app_owner"),
    ]:
        template = template.replace(placeholder, replacement)
    page = generated / "auth_app_page.goose"
    page.write_text(template)
    client = generated / "client.goose"
    subprocess.run([
        str(TOOL / "bin/goosew"), str(client), "--stdlib", str(TOOL / "stdlib-web"),
        "-O2", "--wasm-max-pages", "256", "-o", str(ROOT / "build/public/auth-app.wasm"),
    ], cwd=ROOT, check=True)
    manifest = json.loads((generated / "manifest.json").read_text())
    (out / "source-manifest.json").write_text(json.dumps({
        "profile": "authenticated-actions-v1",
        "entry": "examples/auth_app/AuthApp.gsx",
        "route": "/auth-app",
        "manifest": manifest,
        "nativeRoute": "reactor auth adapter",
        "privateTicket": "cookie-only",
    }, indent=2) + "\n")
    paths=set()
    for directory in ['examples/auth_app','extensions/auth','packages/compiler','packages/formatting','packages/runtime/tasks','packages/browser']:
        paths.update(path for path in (ROOT/directory).rglob('*') if path.is_file() and '__pycache__' not in path.parts)
    paths.update(ROOT/path for path in ['scripts/build-auth.py','scripts/gsxc','scripts/goose','scripts/compiler_bootstrap.py','website/host/reactor.goose','website/host/reactor.build','packages/server/transport.c'])
    digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
    (out/'build-manifest.json').write_text(json.dumps({
        'profile':'local-auth-application-v1',
        'sourcesSha256':{str(path.relative_to(ROOT)):digest(path) for path in sorted(paths)},
        'outputsSha256':{str(path.relative_to(ROOT)):digest(path) for path in sorted(generated.glob('*.goose'))}|{'build/public/auth-app.wasm':digest(ROOT/'build/public/auth-app.wasm')},
        'productionHosting':False,'generalAuthContext':False,
    },indent=2)+'\n')
    finish(ROOT, "auth-application", before_raw, plan)
    return manifest


if __name__ == "__main__":
    print(json.dumps(build(), indent=2))
```
<!-- /gandr:example -->

The native adapter explicitly handles this application's generated action routes.
Password verification runs on bounded workers attached to the HTTP reactor;
request handlers submit and return. Disconnected/cancelled requests lose result
publication authority. Public state exposes a user id, while the private session
ticket stays in a host-only HttpOnly cookie. The server checks the cookie again
for protected operations; changing the client state does not grant access.

Personalized SSR is no-store, initializes only safe public values and leaves the
password empty. Resuming that state does not sign in again. The server is local
HTTP: its development cookie is deliberately not a production Secure-cookie/TLS
profile. Accounts and sessions disappear when the process stops. Email ownership,
recovery, durable storage, permissions and general compiler-propagated auth context
remain follow-ups. See the [HTTP contract](index.md) and the [authentication roadmap](../../design/release-plan.md).


## Trusted context in a server action

The protected operation now declares a server-only `RequestContext` parameter
and uses its typed authentication/user-id projections. Generated dispatch supplies
that context; the browser calls the action without an identity argument. The
protected operation no longer needs an application-specific lookup interceptor.
The auth package still owns signup, password verification and logout transport.

See [RequestContext in the reference](../../reference/request-context.md) and the
actual Server.gsx tab in the example. This first slice is limited to server
actions; general authenticated async-view/SSR context remains separate.


## Authenticated async reads

The same ordinary server read can run in process for SSR and through generated
RPC on browser refresh. Declare `context: RequestContext` first on the server;
callers omit it. Shared wrappers keep the same native request context while
suspended. Context and cookie tickets stay out of public RPC arguments and the
resumable state image.

Sign in with the application above, then reload this read example. The three
public values are server-derived; the direct and wrapped reads deliberately wait
on a local HTTP capability. Changing Input refreshes those reads through typed
RPC. Initial completed SSR resumes without repeating them.

<!-- gandr:example {"ref":"ExampleAuthenticatedReadsPlayer"} -->

**`AuthReads.gsx`**

```gsx
fn AuthReads() {
    signal value = 1;
    signal user = currentUser();
    signal direct = loadViewer(value);
    signal wrapped = viewer(value);

    return (
        <section>
            <h1>Authenticated async reads</h1>
            <p>User: <strong>{user}</strong></p>
            <p>Input: <strong>{value}</strong></p>
            <p>Direct read: <strong>{direct}</strong></p>
            <p>Wrapped read: <strong>{wrapped}</strong></p>
            <button onClick={() => value += 1}>Refresh reads</button>
        </section>
    );
}
```


**`Functions.gsx`**

```gsx
async fn viewer(value: i64) -> i64 {
    return wrappedViewer(value);
}
```


**`Server.gsx`**

```gsx
extern async fn pause(value: i64) -> i64;

server async fn currentUser(context: RequestContext) -> i64 {
    return context.user_id;
}

server async fn loadViewer(context: RequestContext, value: i64) -> i64 {
    let settled = pause(value);
    if context.authenticated { return context.user_id + settled; }
    return 0;
}

server async fn wrappedViewer(value: i64) -> i64 {
    return loadViewer(value);
}
```


**`Backend.goose`**

```goose
namespace auth_reads_support;
import std;
import async_tasks;
import auth_http from "../../extensions/auth/http";
fn context_user_id(id: i64) -> i64 { return auth_http::user_id(id); }
fn context_authenticated(id: i64) -> bool { return context_user_id(id) > 0; }
fn context_valid(id: i64, port: i32) -> bool { return auth_http::context_valid(id, port); }
fn request(name: const u8[:], value: i64) -> async_tasks::Request {
    assert(name == "pause");
    var path: u8[>..] = []; format(path, "/compiled-async/input/", value);
    return async_tasks::request(1, path, value);
}
```


**`page.goose.in`**

```text
// Native HTTP adapter; component values, continuations and publication are generated.
namespace auth_reads_page;
import std;
import os;
import auth_http from "../../extensions/auth/http";
import base64;
import auth_reads;
import auth_reads_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = auth_reads; namespace view = auth_reads_owner; namespace q = async_tasks;
extern fn r_no_store(id:i64) -> bool;
extern fn r_now() -> i64;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame { id: i64 = 0, port: i32 = 0, state: view::Owner = view::empty(), next: i32 = 1, continuation_tag: i32 = 0, next_continuation_tag: i32 = -2, failed: bool = false, bindings: Binding[128] = [Binding {}; 128] }
var frames: Frame[16]; var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/auth-reads.wasm", wasm)); }
fn drain(f: Frame&) {
    var admission_failed = false;
    loop {
        let work, ok = view::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE {
            if f.continuation_tag != 0 && !view::has_continuations(f.state) { r_cancel(f.id, f.continuation_tag); f.continuation_tag = 0; }
            for i in 128 { if f.bindings[i].tag != 0 && f.bindings[i].ticket.owner == work.ticket.owner { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CANCEL {
            for i in 128 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, work.ticket) { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CONTINUE {
            if f.continuation_tag != 0 { continue; }
            let tag = f.next_continuation_tag; if tag >= -1 || tag <= -2147483647 || !r_timer(f.id, tag, 0) { view::dispose(f.state); f.continuation_tag=0; f.failed=true; admission_failed=true; continue; } f.next_continuation_tag -= 1; f.continuation_tag=tag;
        } else {
            let tag = f.next; f.next++;
            if work.request.operation != 1 || tag <= 0 || tag >= 0x7fffffff || f.bindings[tag % 128].tag != 0 {
                view::complete(f.state, work.ticket, 503, ""); continue;
            }
            f.bindings[tag % 128] = Binding { tag: tag, ticket: work.ticket };
            if !r_get(f.id, tag, f.port, work.request.bytes[..work.request.size]) {
                f.bindings[tag % 128] = Binding {}; view::complete(f.state, work.ticket, 503, "");
            }
        }
    }
    if admission_failed { r_cancel(f.id, -1); r_reply_type(f.id, 503, 0, "async continuation admission failed"); }
}
fn publish(f: Frame&) {
    drain(f); if f.failed { return; } r_cancel(f.id, -1);
    if f.state.status == q::PENDING {
        let due = view::deadline(f.state);
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { view::dispose(f.state); drain(f); r_reply_type(f.id, 503, 0, "async signal deadline admission failed"); }
        return;
    }
    if f.state.status != q::SUCCEEDED || !f.state.has_view {
        r_reply_type(f.id, if f.state.status == q::TIMED_OUT { 504 } else { 502 }, 0, "initial async signal data failed"); return;
    }
    var out: u8[>..] = [];
    out.append("""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Authenticated async reads</title><link rel="stylesheet" href="/customer.css"></head><body><main><header><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
    model::html(out, f.state.published);
    out.append("""</div><p>Diagnostic host state (outside the held view):</p><pre id="solid-task-status"></pre><button id="solid-dispose">Dispose component</button><p>Sign in using the authenticated application, then reload this page. Native SSR and browser reads use the same verified cookie; private context is never a public argument. This demonstrates reads, not login or permission policy.</p></main><script id="solid-state" type="application/octet-stream" data-wasm="/auth-reads.wasm">""");
    let image: model::State[1] = [f.state.published]; base64::encode(out, image.to_bytes());
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(f.id, 200, 1, out);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/auth-reads.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/auth-reads" { return false; }
    r_no_store(id);
    if !auth_http::read_context_valid(id,port) { r_reply_type(id,403,0,"request context rejected"); return true; }
    let slot = id % 16; if frames[slot].id != 0 { r_reply_type(id, 503, 0, "async signal admission full"); return true; }
    frames[slot] = Frame { id: id, port: port, state: view::begin(r_now(),id) }; publish(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 16; if frames[slot].id != id { return false; }
    if tag < -1 { if frames[slot].continuation_tag != tag { return false; } frames[slot].continuation_tag=0; view::advance(frames[slot].state,r_now()); view::continue_pending(frames[slot].state); publish(frames[slot]); return true; }
    view::advance(frames[slot].state, r_now());
    if tag > 0 {
        let binding = frames[slot].bindings[tag % 128];
        if binding.tag == tag { frames[slot].bindings[tag % 128] = Binding {}; view::complete(frames[slot].state, binding.ticket, status, body); }
    }
    publish(frames[slot]); return true;
}
fn closed(id: i64) {
    let slot = id % 16; if frames[slot].id != id { return; }
    view::dispose(frames[slot].state); drain(frames[slot]); frames[slot] = Frame {};
}
```


**`build.py`**

```python
#!/usr/bin/env python3
"""Build the bounded native-context async-read example."""
from pathlib import Path
import subprocess,json,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
raw,plan=capture(ROOT,'auth-reads')
OUT=ROOT/'build/auth-reads';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/auth_reads/AuthReads.gsx','--root','AuthReads','--async-view','--functions','examples/auth_reads/Functions.gsx','--server-functions','examples/auth_reads/Server.gsx','--support','examples/auth_reads/Backend.goose','--namespace','auth_reads','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'auth_reads_page.goose').write_bytes((ROOT/'examples/auth_reads/page.goose.in').read_bytes())
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/auth-reads.wasm')],cwd=ROOT,check=True)
finish(ROOT,'auth-reads',raw,plan)
```
<!-- /gandr:example -->

See [RequestContext](../../reference/request-context.md) for the actual server
source and native host contract. The example is no-store and local-only; no
general permission, durable account or automatic cross-tab session policy is
supplied.
