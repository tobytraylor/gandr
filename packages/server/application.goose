import http_policy from "./native";
// Canonical native host for a generated Gandr application.
//
// The application model and this host are staged together in the generated
// application directory by the distribution build; app_model is deliberately
// the only application-specific import here.  This host is
// a small HTTP asset/SSR shell: it does not implement server functions,
// streaming SSR, or a second application runtime.  The browser resumes the
// same generated model from #solid-state using the ordinary solid bridge.
import std;
import application_dev from "./development";
import os;
import base64;
import app_model;
import ports;
import gzip_response from "./native/gzip_response";
import compress from "./third_party/goose_compress";

const APPLICATION_WORKERS: i32 = 1;

extern fn r_start(port: i32, capacity: i32, deadline_ms: i64, work_limit: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_data(out: u8[>..]&);
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_finish() -> i32;

var wasm: u8[>..] = [];
// During watch, a page may gain its first ref without restarting this host.
// Only these fixed generated asset names are read; request paths never reach IO.
fn ref_binding_asset(name: const u8[:], stored: const u8[:], out: u8[>..]&) -> bool {
    if application_dev::enabled { return read_file(name, out); }
    out.append(stored); return out.len > 0;
}
var browser_bindings:     u8[>..] = [];
var browser_binding_host: u8[>..] = [];
var bridge:               u8[>..] = [];
var css:                  u8[>..] = [];
var colocated_css:        u8[>..] = [];
var runtime:              u8[>..] = [];
var memory:               u8[>..] = [];
var floats:               u8[>..] = [];
var math:                 u8[>..] = [];
var has_css:              bool    = false;
var dev_mode:             bool    = false;
var dev_css_path:         u8[>..] = [];
var dev_css_revision:     u8[>..] = [];
var dev_css_js:           u8[>..] = [];
var dev_state:            u8[>..] = [];
var dev_reload:           u8[>..] = [];
var dev_revision:         u8[>..] = [];
// Sequential handlers share this program-owned buffer. Native replies consume
// writable bytes or own a copied suffix; no borrowed Goose slice is retained.
var response_workspace: u8[>..] = [];

fn css_revision(bytes: const u8[:], out: u8[>..]&) {
    var value: i64 = 17;
    for c in bytes { value = (value * 33 + c) % 2147483647; }
    format(out, bytes.len, "-", value);
}
fn refresh_dev_css() -> bool {
    if !dev_mode { return false; }
    var next: u8[>..] = []; if !read_file(dev_css_path, next) || next.len > 262144 { return false; }
    css.clear(); css.append(next); dev_css_revision.clear(); css_revision(css, dev_css_revision); has_css = true; return true;
}
fn dev_asset(out: u8[>..]&, path: const u8[:]) -> bool { if !dev_mode { return false; } return read_file(path, out); }

fn load_assets() {
    application_dev::load();
    if app_model::CLIENT_SUPPORTED {
        assert(read_file("app.wasm", wasm));
        assert(wasm.len <= 1024 * 1024);
        assert(read_file("application-bridge.js", bridge));
    }
    // CSS is optional.  When the generated app supplies it, the file is
    // preloaded and served from the same explicit allowlist as the Wasm.
    var mode: u8[>..] = []; dev_mode = env("GANDR_DEV_MODE", mode) && mode == "1";
    if dev_mode {
        assert(env("GANDR_DEV_CSS", dev_css_path) && dev_css_path.len > 0 && dev_css_path[0] == '/');
        if file_exists(dev_css_path) { assert(refresh_dev_css()); } else { has_css = false; }
        assert(read_file("dev-css.js", dev_css_js));
        var state_flag: u8[>..] = []; let state_mode = env("GANDR_DEV_STATE", state_flag) && state_flag == "1";
        if state_mode { assert(read_file("dev-state.json", dev_state)); assert(read_file("dev-reload.js", dev_reload)); var revision_bytes: u8[>..] = []; revision_bytes.append(wasm); revision_bytes.append(dev_state); revision_bytes.append(dev_reload); css_revision(revision_bytes, dev_revision); }
    } else { has_css = read_file("app.css", css); }
    assert(!has_css || css.len <= 262144);
    if !application_dev::live_colocated_css() && file_exists("colocated.css") {
        assert(read_file("colocated.css", 0, 262145, colocated_css) >= 0 && colocated_css.len <= 262144);
    }
    if file_exists("bindings.js") { assert(read_file("bindings.js", browser_bindings)); assert(read_file("browser-host.js", browser_binding_host)); }
    assert(read_file("vendor/runtime.js", runtime));
    assert(read_file("vendor/memory.js", memory));
    assert(read_file("vendor/float.js", floats));
    assert(read_file("vendor/math.js", math));
}

fn reply(output: gzip_response::Workspace&, id: i64, status: i32, mime: i32, body: const u8[:]) {
    let accepted = if APPLICATION_WORKERS > 1 { gzip_response::reply(output, id, status, mime, body, true) }
        else { r_reply_type(id, status, mime, body) };
    if !accepted {
        r_reply_type(id, 500, 0, "response exceeds server capacity");
    }
}

fn document(out: u8[>..]&, image: const app_model::State[1]&) {
    out.append("<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><link rel=\"icon\" href=\"data:,\"><title>Gandr application</title>");
    if has_css { out.append("<link rel=\"stylesheet\" href=\"/app.css"); if dev_mode { out.append("?rev="); out.append(dev_css_revision); } out.append("\" data-gandr-dev-css=\"true\">"); }
    if application_dev::live_colocated_css() { application_dev::colocated_head(out); }
    else if colocated_css.len > 0 { out.append("<link rel=\"stylesheet\" href=\"/colocated.css\">"); }
    application_dev::head(out);
    out.append("<main><div id=\"solid-view\">");
    app_model::html(out, image[0]);
    out.append("</div>");
    if app_model::CLIENT_SUPPORTED {
        out.append("<script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"/app.wasm\" data-gs-replay-clicks=\"1\">");
        base64::encode(out, image.to_bytes());
        out.append("</script><script type=\"module\" src=\"/application-bridge.js\"></script>");
        if dev_mode && !application_dev::watching() { out.append("<script type=\"module\" src=\"/dev-css.js\"></script>"); }
        if dev_revision.len > 0 { out.append("<script id=\"solid-dev-state\" type=\"application/json\">"); out.append(dev_state); out.append("</script><script type=\"module\" src=\"/dev-reload.js\" data-gandr-dev-revision=\""); out.append(dev_revision); out.append("\"></script>"); }
    }
    out.append("</main></html>");
}

fn request(output: gzip_response::Workspace&, id: i64, path: const u8[:]) -> bool {
    // The transport supplies the raw request target.  Queries are ignored
    // only after the path is separated; no request target reaches the disk.
    let query = find(path, "?");
    let clean = if query >= 0 { path[..query] } else { path };
    var development: u8[>..] = []; let development_mime = application_dev::asset(clean, development);
    if development_mime >= 0 { reply(output, id, 200, development_mime, development); return true; }
    if clean == "/health" { reply(output, id, 200, 0, "ok"); return true; }
    if clean == "/app.wasm" { reply(output, id, 200, 3, wasm); return true; }
    if clean == "/bindings.js" { var asset: u8[>..] = []; if ref_binding_asset("bindings.js", browser_bindings, asset) { reply(output, id, 200, 2, asset); return true; } }
    if clean == "/browser-host.js" { var asset: u8[>..] = []; if ref_binding_asset("browser-host.js", browser_binding_host, asset) { reply(output, id, 200, 2, asset); return true; } }
    if clean == "/application-bridge.js" { reply(output, id, 200, 2, bridge); return true; }
    if dev_mode && clean == "/dev-css.js" { reply(output, id, 200, 2, dev_css_js); return true; }
    if dev_revision.len > 0 && clean == "/dev-reload.js" { reply(output, id, 200, 2, dev_reload); return true; }
    if dev_revision.len > 0 && clean == "/dev-state.json" { reply(output, id, 200, 0, dev_state); return true; }
    if dev_revision.len > 0 && clean == "/__gandr_dev/app-revision" { reply(output, id, 200, 0, dev_revision); return true; }
    if clean == "/app.css" && has_css { reply(output, id, 200, 4, css); return true; }
    if clean == "/colocated.css" && colocated_css.len > 0 { reply(output, id, 200, 4, colocated_css); return true; }
    if dev_mode && clean == "/__gandr_dev/revision" { if refresh_dev_css() { reply(output, id, 200, 0, dev_css_revision); } else { reply(output, id, 404, 0, "dev css unavailable"); } return true; }
    if dev_mode && clean == "/__gandr_dev/css" { if refresh_dev_css() { reply(output, id, 200, 4, css); } else { reply(output, id, 404, 0, "dev css unavailable"); } return true; }
    if clean == "/vendor/runtime.js" { reply(output, id, 200, 2, runtime); return true; }
    if clean == "/vendor/memory.js" { reply(output, id, 200, 2, memory); return true; }
    if clean == "/vendor/float.js" { reply(output, id, 200, 2, floats); return true; }
    if clean == "/vendor/math.js" { reply(output, id, 200, 2, math); return true; }
    if clean != "/" { reply(output, id, 404, 0, "not found"); return true; }
    let prepared = app_model::try_initial(); if !prepared.ok { reply(output, id, 500, 0, "resource initialization failed"); return true; }
    let image: app_model::State[1] = [prepared.state];
    response_workspace.clear();
    document(response_workspace, image);
    reply(output, id, 200, 1, response_workspace);
    return true;
}

fn main() {
    let argv = args();
    var port:     i64 = 5590;
    var capacity: i64 = 8192;
    if argv.len > 1 { let n, ok = parse_int(argv[1]); assert(ok); port = n; }
    if argv.len > 2 { let n, ok = parse_int(argv[2]); assert(ok); capacity = n; }
    assert(local_ports::valid(port) && capacity > 0 && capacity <= 8192);
    load_assets();
    let started = r_start(port as i32, capacity as i32, 1500, 16);
    if started != 0 { abort(str("Cannot start Gandr application on 127.0.0.1:", port, " (libuv error ", started, ")")); }
    print("Gandr application on http://127.0.0.1:", port);
    application_worker_requests();
    assert(r_finish() == 0);
}

fn application_worker_requests() {
    var output = gzip_response::Workspace {};
    var data: u8[>..] = [];
    loop {
        let event = http_policy::next();
        if event == 0 { break; }
        if event != 1 { continue; }
        let id = r_id();
        data.clear();
        r_data(data);
        request(output, id, data);
    }
}
