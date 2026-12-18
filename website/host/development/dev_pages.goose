// Opt-in development snapshots. Production never opens this directory.
namespace dev_pages;
import std;
import os;
import json;
import sha256 from "../../../packages/compiler";

var directory: u8[>..] = [];
fn load() {
    directory.clear();
    if env("GANDR_WEBSITE_DEV", directory) && directory.len > 0 {
        assert(directory[0] == '/');
    }
}
fn enabled() -> bool { return directory.len > 0; }
fn digest_name(value: const u8[:]) -> bool {
    if value.len != 64 { return false; }
    for c in value { if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) { return false; } }
    return true;
}
fn version(out: u8[>..]&) -> bool {
    if !enabled() { return false; }
    if !read_file(str(directory, "/current.json"), out) { out.append("{\"revision\":\"0\",\"kind\":\"page\",\"routes\":{}}"); }
    return true;
}
fn asset(path: const u8[:], out: u8[>..]&) -> i32 {
    if !enabled() { return -1; }
    if path == "/__gandr/dev/version" { version(out); return 6; }
    if path == "/__gandr/dev/client.js" {
        if read_file(str(directory, "/client.js"), out) { return 2; }
        return -1;
    }
    let prefix = "/__gandr/dev/wasm/";
    if starts_with(path, prefix) && ends_with(path, ".wasm") {
        let hash = path[prefix.len..path.len - 5];
        if !digest_name(hash) { return -1; }
        var bytes: u8[>..] = [];
        if read_file(str(directory, "/assets/", hash, ".wasm"), bytes) && sha256::hex(bytes) == hash { out.append(bytes); return 3; }
    }
    return -1;
}
fn page(path: const u8[:], head: u8[>..]&, body: u8[>..]&, image: u8[>..]&, wasm: u8[>..]&, sources: u8[>..]&) -> bool {
    if !enabled() { return false; }
    var manifest: u8[>..]         = []; if !version(manifest) { return false; }
    var nodes:    json::Node[>..] = []; var scratch: u8[>..] = [];
    let root, error = json::parse(manifest, nodes, scratch); if error.len > 0 { return false; }
    let hash, ok = json::as_string(json::member(json::member(root, "routes"), path));
    if !ok || !digest_name(hash) { return false; }
    var bytes: u8[>..] = [];
    if !read_file(str(directory, "/pages/", hash, ".json"), bytes) || sha256::hex(bytes) != hash { return false; }
    var values: json::Node[>..] = []; var strings: u8[>..] = [];
    let capsule, parse_error = json::parse(bytes, values, strings); if parse_error.len > 0 { return false; }
    let format, valid = json::as_string(json::member(capsule, "format")); if !valid || format != "gandr-dev-page-v1" { return false; }
    let h, h_ok = json::as_string(json::member(capsule, "head")); let b, b_ok = json::as_string(json::member(capsule, "body"));
    let i, i_ok = json::as_string(json::member(capsule, "image")); let w, w_ok = json::as_string(json::member(capsule, "wasm"));
    let s, s_ok = json::as_string(json::member(capsule, "sources"));
    if !h_ok || !b_ok || !i_ok || !w_ok || !s_ok { return false; }
    head.append(h); body.append(b); image.append(i); wasm.append(w); sources.append(s); return true;
}

fn removed(path: const u8[:]) -> bool {
    if !enabled() { return false; }
    var raw:   u8[>..]         = []; if !version(raw) { return false; }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = [];
    let root, error = json::parse(raw, nodes, scratch); if error.len > 0 { return false; }
    let hash, ok = json::as_string(json::member(json::member(root, "routes"), path)); return ok && hash == "-";
}
