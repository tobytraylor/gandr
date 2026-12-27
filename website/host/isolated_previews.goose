// The website composes independent demos whose ordinary Goose package names
// collide. Keep each typed model in its canonical standalone compilation;
// this host serves only checked initial HTML, state and matching client Wasm.
namespace isolated_previews;
import std;
import os;
import json;
import base64;
import sha256 from "../../packages/compiler";
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Preview {
    url:  i64 = 0, url_len: i64 = 0, wasm_url: i64 = 0, wasm_url_len: i64 = 0,
    page: i64 = 0, page_len: i64 = 0, wasm: i64 = 0, wasm_len: i64 = 0,
}
var previews: Preview[>..] = [];
var bytes:    u8[>..]      = [];
fn text(node: json::Node?, key: const u8[:]) -> const u8[:] {
    let value, ok = json::as_string(json::member(node, key)); assert(ok); return value;
}
fn asset(assets: json::Node?, key: const u8[:], file: const u8[:], limit: i64, out: u8[>..]&) {
    let item = json::member(assets, key);
    assert(text(item, "file") == file && read_file(file, out));
    let size, ok = json::as_i64(json::member(item, "bytes"));
    assert(ok && size == out.len && size > 0 && size <= limit);
    assert(text(item, "sha256") == sha256::hex(out));
}
fn source(doc: json::Node?, file: const u8[:]) {
    let sources = json::member(doc, "sources"); assert(sources); var item = sources.first;
    while item {
        if text(item, "path") == file {
            var data: u8[>..] = []; assert(read_file(file, data));
            assert(text(item, "sha256") == sha256::hex(data)); return;
        }
        item .= item.next;
    }
    assert(false);
}
fn load_assets() {
    previews.clear(); bytes.clear();
    var raw:   u8[>..]         = []; assert(read_file("build/isolated-previews/manifest.json", raw) && raw.len <= 65536);
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, decoded); assert(error.len == 0);
    let version, ok = json::as_i64(json::member(doc, "format")); assert(ok && version == 1);
    let list = json::member(doc, "previews"); assert(list); var item = list.first;
    while item {
        assert(previews.len < 3); let slug = text(item, "slug");
        assert(slug == "i18n" || slug == "enum-callback" || slug == "record-text-arguments");
        let url = str("/demos/", slug); assert(text(item, "url") == url);
        for old in previews { assert(bytes[old.url..old.url + old.url_len] != url); }
        if slug == "i18n" || slug == "enum-callback" {
            source(item, "build/packages/i18n/messages.goose");
            source(item, if slug == "i18n" { "examples/i18n_gsx/Component.gsx" } else { "examples/components/EnumCallback.gsx" });
        } else {
            source(item, "examples/modules/record-text-args/App.gsx");
            source(item, "examples/modules/record-text-args/helpers/people.goose");
        }
        let assets = json::member(item, "assets");
        let base = str("build/isolated-previews/", slug, "/");
        var body: u8[>..] = []; var state: u8[>..] = []; var wasm: u8[>..] = [];
        asset(assets, "body", str(base, "body.html"), 65536, body);
        asset(assets, "state", str(base, "state.bin"), 65536, state);
        asset(assets, "wasm", str(base, "client.wasm"), 1048576, wasm);
        var preview = Preview { url: bytes.len, url_len: url.len }; bytes.append(url);
        let wasm_url = str("/_previews/", slug, "/client.wasm");
        preview.wasm_url = bytes.len; preview.wasm_url_len = wasm_url.len; bytes.append(wasm_url);
        preview.wasm = bytes.len; preview.wasm_len = wasm.len; bytes.append(wasm);
        var page: u8[>..] = [];
        page.append("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Gandr example</title><link rel=\"icon\" href=\"/logo.png\" type=\"image/png\"><link rel=\"stylesheet\" href=\"/site.css\"></head><body><div id=\"solid-view\">");
        page.append(body); page.append("</div><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"");
        page.append(wasm_url); page.append("\">"); base64::encode(page, state);
        page.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>");
        preview.page = bytes.len; preview.page_len = page.len; bytes.append(page); previews.push(preview);
        item .= item.next;
    }
    assert(previews.len == 3);
}
fn handle(id: i64, path: const u8[:]) -> bool {
    let normalized = if path.len > 1 && path[path.len - 1] == '/' { path[..path.len - 1] } else { path };
    for preview in previews {
        if normalized == bytes[preview.url..preview.url + preview.url_len] { r_reply_type(id, 200, 1, bytes[preview.page..preview.page + preview.page_len]); return true; }
        if path == bytes[preview.wasm_url..preview.wasm_url + preview.wasm_url_len] { r_reply_type(id, 200, 3, bytes[preview.wasm..preview.wasm + preview.wasm_len]); return true; }
    }
    return false;
}
