// Shared development-only reload protocol for native application hosts.
namespace application_dev;
import std;
import os;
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
    assert(read_file(str(asset_root, "/dev-watch.js"), script)); value.clear(); preserve = env("GANDR_DEV_STATE", value) && value == "1";
}
var route_revision: u8[>..] = [];
fn begin_request(snapshot: const u8[:]) {
    route_revision.clear(); if modules && snapshot.len == 64 { route_revision.append(snapshot); }
}
fn build_revision(out: u8[>..]&) { if modules && route_revision.len == 64 { out.append(route_revision); } else { out.append(revision); } }

fn head(out: u8[>..]&) {
    if enabled { out.append("<script type=\"module\" src=\"/dev-css.js\"></script>"); }
    if enabled && !preserve { out.append("<script src=\"/dev-watch.js\" defer data-gandr-watch-revision=\""); build_revision(out); out.append("\"></script>"); }
}
fn asset(path: const u8[:], out: u8[>..]&) -> i32 {
    if !enabled { return -1; }
    if path == "/dev-css.js" { css_script.clear(); if read_file(str(asset_root, "/dev-css.js"), css_script) { out.append(css_script); return 2; } return -1; }
    if path == "/__gandr_dev/revision" { if css_refresh() { css_revision(out); return 0; } return -1; }
    if path == "/__gandr_dev/css" { if css_refresh() { out.append(css_bytes); return 4; } return -1; }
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
fn css_revision(out: u8[>..]&) {
    var hash: i64 = 17; for c in css_bytes { hash = (hash * 33 + c) % 2147483647; } format(out, css_bytes.len, "-", hash);
}
