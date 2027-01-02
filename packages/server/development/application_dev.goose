// Shared development-only reload protocol for native application hosts.
namespace application_dev;
import std;
import os;
import json;
var asset_root: u8[>..] = [];
var enabled = false;
var preserve = false;
var modules = false;
var revision: u8[>..] = [];
var script:   u8[>..] = [];
fn load() {
    var value: u8[>..] = []; enabled = env("GANDR_WATCH", value) && value == "1";
    if !enabled { return; }
    // Export/prerender commands run during a watch build without a live revision.
    enabled = env("GANDR_WATCH_REVISION", revision); if !enabled { return; }
    value.clear(); modules = env("GANDR_WATCH_MODULES", value) && value == "1";
    assert(revision.len == 64);
    for c in revision { assert((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')); }
    if !env("GANDR_WATCH_ASSETS", asset_root) { asset_root.append("."); }
    env("GANDR_DEV_CSS", css_path);
    env("GANDR_WATCH_COLOCATED_CSS", colocated_path);
    value.clear(); demand = modules && env("GANDR_DEV_DEMAND", value) && value == "1";
    assert(read_file(str(asset_root, "/dev-watch.js"), script)); value.clear(); preserve = env("GANDR_DEV_STATE", value) && value == "1";
}
var route_revision: u8[>..] = [];
fn begin_request(snapshot: const u8[:]) {
    route_revision.clear(); if modules && snapshot.len == 64 { route_revision.append(snapshot); }
}
fn build_revision(out: u8[>..]&) { if modules && route_revision.len == 64 { out.append(route_revision); } else { out.append(revision); } }

fn colocated_head(out: u8[>..]&) {
    if colocated_refresh() {
        out.append("<link rel=\"stylesheet\" href=\"/colocated.css?rev=");
        css_revision(css_bytes, out);
        out.append("\" data-gandr-dev-css=\"colocated\">");
    }
}
fn head(out: u8[>..]&) {
    if demand { demand_style(out); }
    if enabled { out.append("<script type=\"module\" src=\"/dev-css.js\"></script>"); }
    if enabled && !preserve { out.append("<script src=\"/dev-watch.js\" defer data-gandr-watch-revision=\""); if demand && demand_revision.len == 64 { out.append(demand_revision); out.append("\" data-gandr-watch-demand=\"1\" data-gandr-watch-route=\""); demand_attribute(out, demand_target); } else { build_revision(out); } out.append("\"></script>"); }
}
fn asset(path: const u8[:], out: u8[>..]&, identity: const u8[:] = "") -> i32 {
    if !enabled { return -1; }
    if demand { demand_revision.clear(); demand_target.clear(); let result = demand_asset(path, identity, out); if result >= 0 { return result; } }
    if path == "/dev-css.js" { css_script.clear(); if read_file(str(asset_root, "/dev-css.js"), css_script) { out.append(css_script); return 2; } return -1; }
    if path == "/__gandr_dev/revision" { if css_refresh() { css_revision(css_bytes, out); return 0; } return -1; }
    if path == "/__gandr_dev/css" { if css_refresh() { out.append(css_bytes); return 4; } return -1; }
    if path == "/__gandr_dev/colocated-css-revision" {
        if !live_colocated_css() || !colocated_refresh() { return -1; }
        css_revision(css_bytes, out); return 0;
    }
    if path == "/colocated.css" {
        if !live_colocated_css() || !colocated_refresh() { return -1; }
        out.append(css_bytes); return 4;
    }
    if path == "/__gandr_dev/build-revision" { build_revision(out); return 0; }
    if path == "/dev-watch.js" { out.append(script); return 2; }
    return -1;
}
var css_path:   u8[>..] = [];
var css_bytes:  u8[>..] = [];
var css_script: u8[>..] = [];
fn css_refresh() -> bool {
    css_bytes.clear(); return css_path.len > 0 && read_file(css_path, css_bytes) && css_bytes.len <= 262144;
}
var colocated_path: u8[>..] = [];
fn watching() -> bool { return enabled; }
fn live_colocated_css() -> bool { return enabled && colocated_path.len > 0; }
fn colocated_refresh() -> bool {
    css_bytes.clear();
    return read_file(colocated_path, 0, 262145, css_bytes) >= 0 && css_bytes.len <= 262144;
}
fn css_revision(bytes: const u8[:], out: u8[>..]&) {
    var hash: i64 = 17; for c in bytes { hash = (hash * 33 + c) % 2147483647; } format(out, bytes.len, "-", hash);
}

// Request-driven development only. Route paths are resolved against discovery;
// request bytes never become executable commands or filesystem path segments.
var demand = false;
var demand_revision: u8[>..] = [];
var demand_target:   u8[>..] = [];

extern fn r_dev_watch_start(directory: const u8[:]) -> i64;
extern fn r_dev_watch_cursor() -> i64;
extern fn r_dev_watch_take_inputs() -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_no_store(id: i64) -> bool;
extern fn r_request_timeout(id: i64, timeout: i64) -> bool;
extern fn r_timer(id: i64, token: i32, delay: i64) -> bool;

const CHANGE_NOTIFICATION: i32 = 7;
// One bounded long wait per active development tab, renewed on notification
// or heartbeat. Route demand and diagnostics still use the route endpoint.
struct ChangeWaiter { id: i64 = 0, path: u8[..2048] = "" }
var change_waiters: ChangeWaiter[64] = [ChangeWaiter {}; 64];
fn queue_open_page(path: const u8[:]) {
    var module: u8[>..] = [];
    if !demand_route(path, module) { return; }
    var unused: u8[>..] = [];
    demand_ready(path, module, "", false, unused);
}
fn change_reply(id: i64, cursor: i64) {
    if cursor == 0 { r_reply_type(id, 503, 0, "File notifications unavailable"); }
    else { r_reply_type(id, 200, 0, str(cursor)); }
}
fn wait_for_change(id: i64, target: const u8[:]) -> bool {
    let prefix = "/__gandr_dev/change/";
    if !demand || !starts_with(target, prefix) { return false; }
    let rest = target[prefix.len..]; let slash = find(rest, "/");
    r_no_store(id);
    let seen, valid = parse_int(if slash > 0 { rest[..slash] } else { "" });
    if !valid || seen < 0 { r_reply_type(id, 400, 0, "Invalid development revision"); return true; }
    let path = rest[slash..];
    let cursor = r_dev_watch_start(str(asset_root, "/development"));
    if cursor == 0 || cursor != seen {
        if cursor != 0 { queue_open_page(path); }
        change_reply(id, cursor); return true;
    }
    for i in change_waiters.len {
        if change_waiters[i].id != 0 { continue; }
        if r_request_timeout(id, 25000) && r_timer(id, 0, 20000) {
            change_waiters[i].id = id; change_waiters[i].path = path;
        } else { change_reply(id, 0); }
        return true;
    }
    change_reply(id, 0); return true;
}
fn change_finished(id: i64, heartbeat: bool = false) -> bool {
    if !demand { return false; }
    for i in change_waiters.len {
        if change_waiters[i].id != id { continue; }
        change_waiters[i].id = 0;
        if heartbeat { change_reply(id, r_dev_watch_cursor()); }
        return true;
    }
    return false;
}
fn changes_ready() {
    let cursor = r_dev_watch_cursor();
    let inputs = r_dev_watch_take_inputs();
    for i in change_waiters.len {
        let id = change_waiters[i].id;
        if id == 0 { continue; }
        if inputs && cursor != 0 { queue_open_page(change_waiters[i].path); }
        change_waiters[i].id = 0; change_reply(id, cursor);
    }
}

fn demand_style(out: u8[>..]&) {
    out.append("""
        <style>
        html.gandr-dev-cold { color-scheme: dark; background: #121318; }
        #gandr-dev-overlay { position: fixed; inset: 0; z-index: 2147483647; display: grid; place-items: center; background: rgb(0 0 0 / .58); pointer-events: none; color: #f1f1f4; color-scheme: dark; font: 14px system-ui, sans-serif; }
        html.gandr-dev-cold #gandr-dev-overlay { background: transparent; }
        #gandr-dev-overlay .gandr-dev-panel { display: flex; align-items: center; gap: .85rem; max-inline-size: min(75ch, calc(100vw - 2rem)); padding: .9rem 1.2rem; border: 1px solid #50515c; border-radius: .65rem; background: #202129; box-shadow: 0 .5rem 2rem #0007; }
        #gandr-dev-status { margin: 0; max-block-size: 40vh; overflow: auto; white-space: pre-wrap; overflow-wrap: anywhere; font: inherit; }
        #gandr-dev-overlay[data-state="error"] #gandr-dev-status { pointer-events: auto; user-select: text; }
        .gandr-dev-spinner { flex: none; inline-size: 1.15rem; block-size: 1.15rem; border: 2px solid #6d7080; border-top-color: #f1f1f4; border-radius: 50%; animation: gandr-dev-spin .8s linear infinite; }
        #gandr-dev-overlay[data-state="error"] .gandr-dev-spinner { display: none; }
        @keyframes gandr-dev-spin { to { transform: rotate(1turn); } }
        @media (prefers-reduced-motion: reduce) { .gandr-dev-spinner { animation: none; } }
        </style>
        """);
}
fn demand_attribute(out: u8[>..]&, value: const u8[:]) {
    for c in value { if c == '&' { out.append("&amp;"); } else if c == '"' { out.append("&quot;"); } else if c == '<' { out.append("&lt;"); } else if c == '>' { out.append("&gt;"); } else { out.push(c); } }
}
fn demand_text(node: json::Node?, key: const u8[:]) -> const u8[:] {
    let value, ok = json::as_string(json::member(node, key)); return if ok { value } else { "" };
}
fn demand_json(out: u8[>..]&, state: const u8[:], identity: const u8[:], message: const u8[:]) {
    out.append("{\"state\":"); json::format_string(out, state); out.append(",\"revision\":"); json::format_string(out, identity);
    out.append(",\"message\":"); json::format_string(out, message); out.push('}');
}
fn demand_route(path: const u8[:], module: u8[>..]&) -> bool {
    var raw:   u8[>..]         = []; if read_file(str(asset_root, "/plan.json"), 0, 4194305, raw) < 0 || raw.len > 4194304 { return false; }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let plan, error = json::parse(raw, nodes, strings);
    if error.len > 0 { return false; } let list = json::member(plan, "routes"); if !list { return false; }
    var route = list.first; while route {
        if demand_text(route, "path") == path {
            let name = demand_text(route, "module"); if name.len != 69 || !starts_with(name, "page_") { return false; }
            for ch in name[5..] { if !((ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f')) { return false; } }
            module.append(name); return true;
        }
        route .= route.next;
    }
    return false;
}
fn demand_ready(path: const u8[:], module: const u8[:], identity: const u8[:], report: bool, out: u8[>..]&) -> bool {
    let folder = str(asset_root, "/development"); var raw: u8[>..] = [];
    if read_file(str(folder, "/inputs.json"), 0, 65537, raw) < 0 || raw.len > 65536 {
        if report { demand_json(out, "building", "", "Preparing development inputs"); }
        return false;
    }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let inputs, error = json::parse(raw, nodes, strings);
    if error.len > 0 {
        if report { demand_json(out, "building", "", "Preparing development inputs"); }
        return false;
    }
    let version = demand_text(inputs, "version"); let state = demand_text(inputs, "state");
    if state != "ready" {
        if report { demand_json(out, if state == "error" { "error" } else { "building" }, "", demand_text(inputs, "message")); }
        return false;
    }
    var status: u8[>..] = []; var found = false;
    if read_file(str(folder, "/status/", module, ".json"), 0, 65537, status) >= 0 && status.len <= 65536 {
        var sn: json::Node[>..] = []; var ss: u8[>..] = []; let receipt, invalid = json::parse(status, sn, ss);
        if invalid.len == 0 && demand_text(receipt, "version") == version {
            found = true; let phase = demand_text(receipt, "state"); let ready = demand_text(receipt, "revision");
            if phase == "ready" && ready == identity && ready.len == 64 {
                if report { demand_json(out, "ready", ready, ""); }
                return true;
            }
            if phase == "error" {
                if report { demand_json(out, "error", "", demand_text(receipt, "message")); }
                return false;
            }
        }
    }
    if !found {
        var request: u8[>..] = []; request.append(version); request.push('\n'); request.append(path);
        let file = str(folder, "/requests/", module, ".txt"); var previous: u8[>..] = [];
        if !read_file(file, previous) || previous != request {
            if !write_file_atomic(file, request) {
                if report { demand_json(out, "error", "", "Cannot queue development build"); }
                return false;
            }
        }
    }
    if report { demand_json(out, "building", "", "Building this page"); }
    return false;
}
fn demand_asset(target: const u8[:], identity: const u8[:], out: u8[>..]&) -> i32 {
    let prefix = "/__gandr_dev/route";
    let scoped = starts_with(target, prefix) && target.len > prefix.len && target[prefix.len] == '/';
    let report = target == prefix || scoped;
    let path = if scoped { target[prefix.len..] } else if report { "/" } else { target };
    var module: u8[>..] = [];
    if !demand_route(path, module) {
        if !report { return -1; }
        demand_json(out, "removed", "", "Route not found"); return 0;
    }
    let ready = demand_ready(path, module, identity, report, out);
    if report { return 0; }
    demand_target.clear(); demand_target.append(path);
    if ready { demand_revision.clear(); demand_revision.append(identity); return -1; }
    out.append("<!doctype html><html lang=\"en\" class=\"gandr-dev-cold\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Building · Gandr</title>");
    demand_style(out);
    out.append("</head><body><main id=\"gandr-dev-overlay\" data-state=\"building\"><div class=\"gandr-dev-panel\" role=\"status\"><span class=\"gandr-dev-spinner\" aria-hidden=\"true\"></span><pre id=\"gandr-dev-status\">Building this page…</pre></div></main><script src=\"/dev-watch.js\" defer data-gandr-watch-demand=\"1\" data-gandr-watch-revision=\"\" data-gandr-watch-route=\"");
    demand_attribute(out, target); out.append("\"></script></body></html>");
    return 1;
}
