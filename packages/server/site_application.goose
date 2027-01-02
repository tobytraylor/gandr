import http_policy from "./native";
// Generic native shell for a generated filesystem-site route bundle.
// The site-build helper supplies page_routes; this host deliberately has no
// application-specific route or component imports.
import std;
import application_dev from "./development";
import os;
import base64;
import json;
import routes;
import ports;
import rendering;
import sha256;
import public_assets;
import compress from "./third_party/goose_compress";
import gzip_response from "./native/gzip_response";

const APPLICATION_WORKERS: i32 = 1;

extern fn r_start(port: i32, capacity: i32, deadline_ms: i64, work_limit: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_data(out: u8[>..]&);
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_precompress_brotli(raw: const u8[:], out: u8[>..]&) -> i32;
extern fn r_reply_cached_html(id: i64, raw: const u8[:], gzip: const u8[:], brotli: const u8[:], raw_hash: const u8[:], gzip_hash: const u8[:], brotli_hash: const u8[:]) -> bool;
extern fn r_finish() -> i32;
extern fn gandr_is_symlink(path: const u8[:], length: i64) -> i32;

// During watch, a page may gain its first ref without restarting this host.
// Only these fixed generated asset names are read; request paths never reach IO.
fn ref_binding_asset(name: const u8[:], stored: const u8[:], out: u8[>..]&) -> bool {
    if application_dev::enabled { return read_file(name, out); }
    out.append(stored); return out.len > 0;
}
var browser_bindings:       u8[>..] = [];
var browser_binding_host:   u8[>..] = [];
var bridge:                 u8[>..] = [];
var css:                    u8[>..] = [];
var has_css:                bool    = false;
var runtime:                u8[>..] = [];
var memory:                 u8[>..] = [];
var floats:                 u8[>..] = [];
var math:                   u8[>..] = [];
var task_bridge:            u8[>..] = [];
var export_inventory:       u8[>..] = [];
var export_inventory_first: bool    = true;
struct StaticPage { id: i64, start: i64, length: i64, gzip_start: i64, gzip_length: i64, brotli_start: i64, brotli_length: i64, hash: u8[64], gzip_hash: u8[64], brotli_hash: u8[64] }
var static_pages:  StaticPage[>..] = [];
var static_bytes:  u8[>..]         = [];
var static_gzip:   u8[>..]         = [];
var static_brotli: u8[>..]         = [];
// Each program renders one document at a time. Reply consumes the bytes or
// copies the unsent suffix before the next request clears the workspace.
// Export and cached representations keep their own storage.
var response_workspace: u8[>..] = [];
var response_state:     u8[>..] = [];
struct PublicItem { path_start: i64, path_length: i64, data_start: i64, data_length: i64, mime: i64 }
var public_items: PublicItem[>..] = [];
var public_paths: u8[>..]         = [];
var public_data:  u8[>..]         = [];
fn cached_document(id: i64, out: u8[>..]&) -> bool {
    for page in static_pages { if page.id == id { out.append(static_bytes[page.start..page.start + page.length]); return true; } }
    return false;
}
fn cached_response(output: gzip_response::Workspace&, route: i64, request: i64) -> bool {
    for page in static_pages {
        if page.id == route {
            if !r_reply_cached_html(request, static_bytes[page.start..page.start + page.length], static_gzip[page.gzip_start..page.gzip_start + page.gzip_length], static_brotli[page.brotli_start..page.brotli_start + page.brotli_length], page.hash, page.gzip_hash, page.brotli_hash) {
                reply(output, request, 500, 0, "response exceeds server capacity");
            }
            return true;
        }
    }
    return false;
}
fn static_file(path: const u8[:]) -> u8[>..] { return str(if path == "/" { "" } else { path[1..] }, if path == "/" { "index.html" } else { "/index.html" }); }
fn valid_export_path(path: const u8[:]) -> bool {
    if path.len == 0 || path[0] == '/' { return false; }
    var start: i64 = 0; var at: i64 = 0;
    while at <= path.len {
        if at == path.len || path[at] == '/' {
            let segment = path[start..at];
            if segment.len == 0 || segment == "." || segment == ".." { return false; }
            start = at + 1;
        } else if path[at] == '\\' || path[at] < 32 || path[at] == 127 { return false; }
        at++;
    }
    return true;
}
fn export_inventory_add(path: const u8[:], bytes: const u8[:]) -> u8[64] {
    var relative = path; if relative.len > 0 && relative[0] == '/' { relative = relative[1..]; }
    assert(valid_export_path(relative));
    if !export_inventory_first { export_inventory.push(','); } export_inventory_first = false;
    export_inventory.push('{'); export_inventory.append("\"path\":"); json::format_string(export_inventory, relative);
    let hash = sha256::hex(bytes);
    format(export_inventory, ",\"bytes\":", bytes.len, ",\"sha256\":"); json::format_string(export_inventory, hash); export_inventory.push('}');
    return hash;
}
fn renderer_identity() -> u8[64] {
    let argv = args(); var executable: u8[>..] = [];
    if argv.len == 0 || !read_file(argv[0], executable) { abort("cannot read native renderer identity"); }
    return sha256::hex(executable);
}
fn load_prerendered() {
    if !route_rendering::configured() { return; }
    var raw:   u8[>..]         = []; if !read_file("prerender/hosting.json", raw) { abort("prerender cache is missing; run gandr build"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let manifest, error = json::parse(raw, nodes, scratch); assert(error.len == 0);
    let identity, valid = json::as_string(json::member(manifest, "policy")); if !valid || identity != route_rendering::identity() { abort("prerender policy changed; run gandr build"); }
    let renderer, renderer_ok = json::as_string(json::member(manifest, "renderer")); if !renderer_ok || renderer != renderer_identity() { abort("prerender renderer changed; run gandr build"); }
    let precompressed, precompressed_ok = json::as_i64(json::member(manifest, "precompressed")); if !precompressed_ok || precompressed != 2 { abort("prerender representations changed; run gandr build"); }
    let entries = json::member(manifest, "routes"); assert(entries); var route = entries.first;
    while route {
        let path, path_ok = json::as_string(json::member(route, "path")); assert(path_ok); let id = page_routes::find(path); assert(id >= 0);
        let mode, mode_ok = json::as_string(json::member(route, "mode"));
        let selected = route_rendering::selected(path);
        // The manifest is an exported contract, not an additional route
        // selector.  Refuse a stale/mixed artifact whose declared delivery
        // mode disagrees with the current selection before loading bytes.
        if !mode_ok || (selected && mode != "static") || (!selected && mode != "server") { abort("prerender route mode changed; run gandr build"); }
        if selected {
            let file, file_ok = json::as_string(json::member(route, "file")); let expected = static_file(path); assert(file_ok && file == expected);
            let hash, hash_ok = json::as_string(json::member(route, "sha256")); assert(hash_ok); var bytes: u8[>..] = [];
            if !read_file(str("prerender/", expected), bytes) || bytes.len > 4194304 || sha256::hex(bytes) != hash { abort("prerender bytes changed; run gandr build"); }
            let identity_hash = sha256::hex(bytes);
            let representation = json::member(route, "gzip");
            let gzip_file, gzip_file_ok = json::as_string(json::member(representation, "file"));
            let gzip_hash, gzip_hash_ok = json::as_string(json::member(representation, "sha256"));
            let gzip_size, gzip_size_ok = json::as_i64(json::member(representation, "bytes"));
            var encoded: u8[>..] = [];
            if !gzip_file_ok || gzip_file != str(expected, ".gz") || !gzip_hash_ok || !gzip_size_ok || gzip_size < 18 || gzip_size > bytes.len + bytes.len / 8 + 65536 ||
                !read_file(str("prerender/", gzip_file), encoded) || encoded.len != gzip_size || sha256::hex(encoded) != gzip_hash {
                abort("prerender gzip changed; run gandr build");
            }
            var brotli: u8[>..] = []; var brotli_hash: u8[64] = [0; 64];
            let br = json::member(route, "br");
            if br {
                let br_file, br_file_ok = json::as_string(json::member(br, "file"));
                let br_hash, br_hash_ok = json::as_string(json::member(br, "sha256"));
                let br_size, br_size_ok = json::as_i64(json::member(br, "bytes"));
                if !br_file_ok || br_file != str(expected, ".br") || !br_hash_ok || !br_size_ok || br_size < 1 || br_size > bytes.len + bytes.len / 8 + 65536 ||
                    !read_file(str("prerender/", br_file), brotli) || brotli.len != br_size || sha256::hex(brotli) != br_hash {
                    abort("prerender Brotli changed; run gandr build");
                }
                brotli_hash = sha256::hex(brotli);
            }
            assert(static_bytes.len + bytes.len <= 16777216 && static_gzip.len + static_brotli.len + encoded.len + brotli.len <= 16777216);
            let start = static_bytes.len; let gzip_start = static_gzip.len; let brotli_start = static_brotli.len;
            static_bytes.append(bytes); static_gzip.append(encoded); static_brotli.append(brotli);
            static_pages.push(StaticPage { id: id, start: start, length: bytes.len, gzip_start: gzip_start, gzip_length: encoded.len, brotli_start: brotli_start, brotli_length: brotli.len, hash: identity_hash, gzip_hash: sha256::hex(encoded), brotli_hash: brotli_hash });
        }
        route .= route.next;
    }
    // Required routes come from the current compiled discovery, never the cache.
    var plan: u8[>..] = []; assert(read_file("manifest.json", plan)); var plan_nodes: json::Node[>..] = []; var plan_text: u8[>..] = []; let root, plan_error = json::parse(plan, plan_nodes, plan_text); assert(plan_error.len == 0);
    let discovered = json::member(root, "routes"); assert(discovered); route .= discovered.first;
    while route { let path, ok = json::as_string(json::member(route, "path")); assert(ok); if route_rendering::selected(path) { var found = false; for page in static_pages { if page.id == page_routes::find(path) { found = true; } } if !found { abort("prerender route missing; run gandr build"); } } route .= route.next; }
    // Keep the existing route/representation diagnostics before validating the
    // remaining exported browser and public assets. Nothing is served yet.
    let files = json::member(manifest, "files");
    if files { var file = files.first; while file {
        let name, name_ok = json::as_string(json::member(file, "path")); let size, size_ok = json::as_i64(json::member(file, "bytes")); let hash, hash_ok = json::as_string(json::member(file, "sha256"));
        assert(name_ok && size_ok && hash_ok && valid_export_path(name) && size >= 0);
        var bytes: u8[>..] = []; if !read_file(str("prerender/", name), bytes) || bytes.len != size || sha256::hex(bytes) != hash { abort("prerender export file changed; run gandr build"); }
        file .= file.next;
    } }
}

fn reply(output: gzip_response::Workspace&, id: i64, status: i32, mime: i32, body: const u8[:]) {
    let accepted = if APPLICATION_WORKERS > 1 { gzip_response::reply(output, id, status, mime, body, true) }
                   else { r_reply_type(id, status, mime, body) };
    if !accepted { r_reply_type(id, 500, 0, "response exceeds server capacity"); }
}
fn load_public_assets() {
    public_items.clear(); public_paths.clear(); public_data.clear(); var total: i64 = 0; var count = public_assets::count(); assert(count >= 0 && count <= 128);
    for index in 0..count {
        var bytes: u8[>..] = []; assert(public_assets::read(index, bytes)); assert(bytes.len <= 262144); total += bytes.len; assert(total <= 4194304);
        let path = public_assets::path(index); let expected = public_assets::expected(index); assert(path.len > 1 && path[0] == '/' && expected.len == 64); assert(sha256::hex(bytes) == expected);
        let path_start = public_paths.len; public_paths.append(path); let path_length = path.len; let data_start = public_data.len; public_data.append(bytes); public_items.push(PublicItem { path_start: path_start, path_length: path_length, data_start: data_start, data_length: bytes.len, mime: public_assets::mime(index) });
    }
}
fn reply_public_asset(output: gzip_response::Workspace&, id: i64, path: const u8[:]) -> bool {
    for item in public_items {
        if public_paths[item.path_start..item.path_start + item.path_length] == path {
            reply(output, id, 200, item.mime as i32, public_data[item.data_start..item.data_start + item.data_length]);
            return true;
        }
    }
    return false;
}
fn public_mime_name(mime: i64) -> const u8[:] {
    if mime == 0 { return "text/plain; charset=utf-8"; }
    if mime == 1 { return "text/html; charset=utf-8"; } if mime == 2 { return "text/javascript; charset=utf-8"; }
    if mime == 3 { return "application/wasm"; } if mime == 4 { return "text/css; charset=utf-8"; }
    if mime == 6 { return "application/json"; } if mime == 7 { return "image/png"; }
    if mime == 8 { return "image/jpeg"; } if mime == 9 { return "image/svg+xml"; }
    if mime == 10 { return "image/gif"; } if mime == 11 { return "image/x-icon"; }
    if mime == 12 { return "font/woff2"; } if mime == 13 { return "application/xml; charset=utf-8"; } return "application/octet-stream";
}
fn load_assets(precomputed: bool = true) {
    application_dev::load();
    page_routes::load_assets();
    assert(read_file("application-bridge.js", bridge));
    let stylesheet_total = page_routes::stylesheet_count();
    if stylesheet_total > 1 { abort("filesystem-site first slice supports one shared stylesheet; route-specific CSS is not implemented"); }
    for i in 0..stylesheet_total {
        let file = page_routes::stylesheet_file(i); let bytes = page_routes::stylesheet_bytes(file);
        if bytes.len > 0 { css.append(bytes); css.append("\n"); }
    }
    has_css = css.len > 0;
    if file_exists("bindings.js") { assert(read_file("bindings.js", browser_bindings)); assert(read_file("browser-host.js", browser_binding_host)); }
    assert(read_file("vendor/runtime.js", runtime));
    assert(read_file("vendor/memory.js", memory));
    assert(read_file("vendor/float.js", floats));
    assert(read_file("vendor/math.js", math));
    if file_exists("vendor/task-bridge.js") { assert(read_file("vendor/task-bridge.js", task_bridge)); }
    assert(!has_css || css.len <= 262144);
    load_public_assets();
    if precomputed && !application_dev::enabled { load_prerendered(); }
}
fn document(id: i64, out: u8[>..]&, state: u8[>..]&) -> bool {
    out.clear(); state.clear();
    out.append("<!doctype html><html lang=\"en\"><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">");
    page_routes::head(id, out);
    if has_css { out.append("<link rel=\"stylesheet\" href=\"/app.css\" data-gandr-dev-css=\"true\">"); }
    application_dev::head(out);
    out.append("<main><div id=\"solid-view\">");
    if !page_routes::html(id, out, state) { out.clear(); state.clear(); return false; }
    out.append("</div>"); let wasm = page_routes::wasm(id);
    if wasm.len > 0 { out.append("<script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\""); out.append(wasm); out.append("\" data-gs-replay-clicks=\"1\">"); base64::encode(out, state); out.append("</script><script type=\"module\" src=\"/application-bridge.js\"></script>"); }
    out.append("</main></html>"); return true;
}
fn request(output: gzip_response::Workspace&, id: i64, target: const u8[:]) {
    let q = find(target, "?"); let path = if q >= 0 { target[..q] } else { target };
    if application_dev::wait_for_change(id, path) { return; }
    if application_dev::enabled {
        var development: u8[>..] = []; var normalized_dev: u8[>..] = []; let normalized = page_routes::normalize(normalized_dev, path);
        let development_target = if normalized { normalized_dev } else { path };
        let development_mime = application_dev::asset(development_target, development, page_routes::development_route_revision(development_target));
        if development_mime >= 0 { reply(output, id, 200, development_mime, development); return; }
    }
    if path == "/health" { reply(output, id, 200, 0, "ok"); return; }
    if path == "/bindings.js" || path == "/_pages/bindings.js" { var bytes: u8[>..] = []; if ref_binding_asset("bindings.js", browser_bindings, bytes) { reply(output, id, 200, 2, bytes); return; } }
    if path == "/browser-host.js" || path == "/_pages/browser-host.js" { var bytes: u8[>..] = []; if ref_binding_asset("browser-host.js", browser_binding_host, bytes) { reply(output, id, 200, 2, bytes); return; } }
    if path == "/application-bridge.js" { reply(output, id, 200, 2, bridge); return; }
    if path == "/app.css" && has_css { reply(output, id, 200, 4, css); return; }
    if path == "/vendor/runtime.js" { reply(output, id, 200, 2, runtime); return; }
    if path == "/vendor/memory.js" { reply(output, id, 200, 2, memory); return; }
    if path == "/vendor/float.js" { reply(output, id, 200, 2, floats); return; }
    if path == "/vendor/math.js" { reply(output, id, 200, 2, math); return; }
    if path == "/vendor/task-bridge.js" && task_bridge.len > 0 { reply(output, id, 200, 2, task_bridge); return; }
    if reply_public_asset(output, id, path) { return; }
    var asset_scratch: u8[>..] = []; let asset = page_routes::asset_bytes(path, asset_scratch); if asset.len > 0 { reply(output, id, 200, 3, asset); return; }
    let route = page_routes::find(path); if route < 0 { reply(output, id, 404, 0, "not found"); return; }
    if !application_dev::enabled && cached_response(output, route, id) { return; }
    if !document(route, response_workspace, response_state) { reply(output, id, 500, 0, "resource initialization failed"); return; } reply(output, id, 200, 1, response_workspace);
}
fn make_dirs(path: const u8[:]) {
    var i: i64 = 1; while i < path.len { if path[i] == '/' && !is_dir(path[..i]) { assert(make_dir(path[..i])); } i++; }
    if !is_dir(path) { assert(make_dir(path)); }
}
fn export_public(destination: const u8[:]) {
    for item in public_items { var path = public_paths[item.path_start..item.path_start + item.path_length]; var folder: u8[>..] = []; var last: i64 = 0; for c, i in path { if c == '/' { last = i; } } if last > 0 { format(folder, destination, path[..last]); make_dirs(folder); } var target: u8[>..] = []; format(target, destination, path); let bytes = public_data[item.data_start..item.data_start + item.data_length]; assert(write_file_atomic(target, bytes)); export_inventory_add(path, bytes); }
}
fn reject_symlink_segments(path: const u8[:]) {
    if path.len == 0 || path[0] != '/' { abort("export destination must be an absolute path"); }
    var i: i64 = 1; while i <= path.len { if i == path.len || path[i] == '/' { if gandr_is_symlink(path[..i], i) != 0 { abort("export destination contains a symlink segment"); } } i++; }
}
fn export_file(destination: const u8[:], route: const u8[:], id: i64) -> u8[>..], u8[64] {
    var folder:    u8[>..] = []; format(folder, destination, if route == "/" { "" } else { route }); make_dirs(folder);
    var html_path: u8[>..] = []; format(html_path, folder, "/index.html");
    var html:      u8[>..] = [];
    if !cached_document(id, html) {
        var state: u8[>..] = [];
        if !document(id, html, state) { abort("resource initialization failed during static export"); }
    }
    assert(write_file_atomic(html_path, html)); let hash = export_inventory_add(str("/", static_file(route)), html);
    let wasm = page_routes::wasm(id); if wasm.len > 0 {
        var asset_path:    u8[>..] = []; format(asset_path, destination, wasm);
        var asset_scratch: u8[>..] = []; let asset = page_routes::asset_bytes(wasm, asset_scratch); assert(asset.len > 0);
        var asset_dir:     u8[>..] = []; format(asset_dir, destination, "/_pages"); make_dirs(asset_dir); assert(write_file_atomic(asset_path, asset)); export_inventory_add(wasm, asset);
    }
    return html, hash;
}
fn export_static(destination: const u8[:], selected_only: bool) {
    export_inventory.clear(); export_inventory_first = true;
    var encoder = compress::encoder(compress::GZIP, 3);
    var identity_total: i64 = 0; var encoded_total: i64 = 0; var brotli_total: i64 = 0;
    if destination.len == 0 || destination[0] != '/' || find(destination, "..") >= 0 { abort("export destination must be a canonical absolute path"); }
    // Standalone export never owns an existing directory.  The CLI may stage
    // and atomically promote its build/gandr/static destination separately.
    reject_symlink_segments(destination);
    if file_exists(destination) || is_dir(destination) { abort("export destination already exists; use a fresh directory"); }
    make_dirs(destination);
    var raw: u8[>..] = []; assert(read_file("manifest.json", raw)); var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let root, error = json::parse(raw, nodes, scratch); assert(error.len == 0);
    let routes = json::member(root, "routes"); assert(routes && routes.first); var item = routes.first; var interactive: bool = false;
    var hosting: u8[>..] = []; format(hosting, "{\"format\":", if public_items.len > 0 { 2 } else { 1 }, ",\"precompressed\":2,\"policy\":"); json::format_string(hosting, route_rendering::identity()); hosting.append(",\"renderer\":"); json::format_string(hosting, renderer_identity()); hosting.append(",\"routes\":["); var first = true; var server_required = false;
    while item {
        let path, ok = json::as_string(json::member(item, "path")); assert(ok && path.len > 0); let id = page_routes::find(path); assert(id >= 0);
        let selected = !selected_only || route_rendering::selected(path);
        if !first { hosting.push(','); } first = false; hosting.append("{\"path\":"); json::format_string(hosting, path);
        if selected {
            if page_routes::wasm(id).len > 0 { interactive = true; }
            let html, html_hash = export_file(destination, path, id);
            hosting.append(",\"mode\":\"static\",\"file\":"); let file = static_file(path); json::format_string(hosting, file);
            hosting.append(",\"sha256\":"); json::format_string(hosting, html_hash);
            if html.len > 4194304 || (selected_only && identity_total + html.len > 16777216) { abort("prerender identity cache exceeds server capacity"); }
            identity_total += html.len; var encoded: u8[>..] = []; compress::reset(encoder, compress::GZIP, 3);
            var at: i64 = 0;
            while at < html.len { let end = min(html.len, at + 16384); compress::write(encoder, html[at..end], encoded); at = end; }
            compress::finish(encoder, encoded);
            if encoded.len > html.len + html.len / 8 + 65536 || (selected_only && encoded_total + brotli_total + encoded.len > 16777216) { abort("prerender gzip cache exceeds server capacity"); }
            encoded_total += encoded.len; let gzip_file = str(file, ".gz"); assert(write_file_atomic(str(destination, "/", gzip_file), encoded)); let gzip_hash = export_inventory_add(str("/", gzip_file), encoded);
            hosting.append(",\"gzip\":{\"file\":"); json::format_string(hosting, gzip_file); hosting.append(",\"sha256\":"); json::format_string(hosting, gzip_hash); format(hosting, ",\"bytes\":", encoded.len, "}");
            var brotli: u8[>..] = []; let br_status = r_precompress_brotli(html, brotli);
            if br_status < 0 { abort("prerender Brotli encoding failed"); }
            if br_status == 1 {
                if selected_only && encoded_total + brotli_total + brotli.len > 16777216 { abort("prerender encoded cache exceeds server capacity"); }
                brotli_total += brotli.len; let br_file = str(file, ".br"); assert(write_file_atomic(str(destination, "/", br_file), brotli)); let br_hash = export_inventory_add(str("/", br_file), brotli);
                hosting.append(",\"br\":{\"file\":"); json::format_string(hosting, br_file); hosting.append(",\"sha256\":"); json::format_string(hosting, br_hash); format(hosting, ",\"bytes\":", brotli.len, "}");
            }
        } else { server_required = true; hosting.append(",\"mode\":\"server\""); }
        hosting.push('}'); item .= item.next;
    }
    hosting.push(']'); if public_items.len > 0 { hosting.append(",\"assets\":["); var asset_first = true; for item in public_items { if !asset_first { hosting.push(','); } asset_first = false; hosting.append("{\"path\":"); json::format_string(hosting, public_paths[item.path_start..item.path_start + item.path_length]); hosting.append(",\"bytes\":"); format(hosting, item.data_length, ",\"mime\":"); json::format_string(hosting, public_mime_name(item.mime)); hosting.append(",\"sha256\":"); json::format_string(hosting, sha256::hex(public_data[item.data_start..item.data_start + item.data_length])); hosting.push('}'); } hosting.push(']'); }
    export_public(destination);
    if has_css { var css_path: u8[>..] = []; format(css_path, destination, "/app.css"); assert(write_file_atomic(css_path, css)); export_inventory_add("/app.css", css); }
    if interactive {
        if browser_bindings.len > 0 {
            let binding_dir = str(destination, "/_pages"); make_dirs(binding_dir);
            assert(write_file_atomic(str(binding_dir, "/bindings.js"), browser_bindings)); export_inventory_add("/_pages/bindings.js", browser_bindings); assert(write_file_atomic(str(binding_dir, "/browser-host.js"), browser_binding_host)); export_inventory_add("/_pages/browser-host.js", browser_binding_host);
        }
        var bridge_path:  u8[>..] = []; format(bridge_path, destination, "/application-bridge.js"); assert(write_file_atomic(bridge_path, bridge)); export_inventory_add("/application-bridge.js", bridge);
        var vendor_dir:   u8[>..] = []; format(vendor_dir, destination, "/vendor"); make_dirs(vendor_dir);
        var path_runtime: u8[>..] = []; format(path_runtime, vendor_dir, "/runtime.js"); assert(write_file_atomic(path_runtime, runtime)); export_inventory_add("/vendor/runtime.js", runtime);
        var path_memory:  u8[>..] = []; format(path_memory, vendor_dir, "/memory.js"); assert(write_file_atomic(path_memory, memory)); export_inventory_add("/vendor/memory.js", memory);
        var path_float:   u8[>..] = []; format(path_float, vendor_dir, "/float.js"); assert(write_file_atomic(path_float, floats)); export_inventory_add("/vendor/float.js", floats);
        var path_math:    u8[>..] = []; format(path_math, vendor_dir, "/math.js"); assert(write_file_atomic(path_math, math)); export_inventory_add("/vendor/math.js", math);
        if task_bridge.len > 0 { var path_task: u8[>..] = []; format(path_task, vendor_dir, "/task-bridge.js"); assert(write_file_atomic(path_task, task_bridge)); export_inventory_add("/vendor/task-bridge.js", task_bridge); }
    }
    hosting.append(",\"files\":["); hosting.append(export_inventory); hosting.push(']'); format(hosting, ",\"serverFallback\":", server_required, "}\n");
    assert(write_file_atomic(str(destination, "/hosting.json"), hosting));
}
fn main() {
    let argv = args(); if argv.len == 3 && (argv[1] == "--export" || argv[1] == "--prerender") {
        let building = argv[1] == "--prerender"; load_assets(!building); export_static(argv[2], building || route_rendering::configured()); page_routes::shutdown(); print("Gandr static files written to ", argv[2]); return;
    }
    var port: i64 = 5590; var capacity: i64 = 8192;
    if argv.len > 1 { let n, ok = parse_int(argv[1]); assert(ok); port = n; }
    if argv.len > 2 { let n, ok = parse_int(argv[2]); assert(ok); capacity = n; }
    assert(local_ports::valid(port) && capacity > 0 && capacity <= 8192); load_assets();
    assert(r_start(port as i32, capacity as i32, 1500, 16) == 0); print("Gandr site on http://127.0.0.1:", port);
    application_worker_requests();
    assert(r_finish() == 0);
}
fn application_worker_requests() {
    var output = gzip_response::Workspace {};
    var data: u8[>..] = [];
    loop {
        let event = http_policy::next(); if event == 0 { break; }
        let id = r_id();
        if event == 1 {
            data.clear(); r_data(data);
            page_routes::begin_request(); application_dev::begin_request(page_routes::development_revision());
            request(output, id, data);
        } else if event == 2 { application_dev::change_finished(id, true); }
        else if event == 3 { application_dev::change_finished(id); }
        else if event == application_dev::CHANGE_NOTIFICATION { application_dev::changes_ready(); }
    }
    page_routes::shutdown();
}
