// Stable Source-view reader. Copied by the generator; captured source is data.
namespace example_sources;
import std;
import os;
import json;
import sha256 from "../../../packages/compiler";
const MAX_SOURCE_DATA:  i64 = 16777216;
const MAX_PAYLOAD_DATA: i64 = 4194304;
struct Text { start: i64 = 0, len: i64 = 0 }
struct Entry { name: Text, source: Text, info: Text, aliases: Text, has_aliases: bool, first: i64, count: i64 }
struct File { path: Text, bytes: Text }
struct Redirect { from: Text, to: Text }
root struct Snapshot {
    text: u8[>..] = [], entries: Entry[>..] = [], files: File[>..] = [], redirects: Redirect[>..] = [],
    map:  Text    = Text {}, revision: u8[>..] = [],
}
var first = Snapshot { .. }; var second = Snapshot { .. }; var use_first = false; var loaded = false;
fn store(s: Snapshot&, bytes: const u8[:]) -> Text {
    let value = Text { start: s.text.len, len: bytes.len }; s.text.append(bytes); return value;
}
fn view(s: const Snapshot&, t: Text) -> const u8[:] { return s.text[t.start..t.start + t.len]; }
fn valid_revision(bytes: const u8[:]) -> bool {
    if bytes.len != 65 || bytes[64] != '\n' { return false; }
    for c in bytes[..64] { if !(c >= '0' && c <= '9') && !(c >= 'a' && c <= 'f') { return false; } }
    return true;
}
fn valid_name(bytes: const u8[:]) -> bool {
    if bytes.len == 0 { return false; }
    for c in bytes { if !(c >= 'A' && c <= 'Z') && !(c >= 'a' && c <= 'z') && !(c >= '0' && c <= '9') && c != '_' { return false; } }
    return true;
}
fn valid_digest(bytes: const u8[:]) -> bool {
    if bytes.len != 64 { return false; }
    for c in bytes { if !(c >= '0' && c <= '9') && !(c >= 'a' && c <= 'f') { return false; } }
    return true;
}
fn load(s: Snapshot&, expected: const u8[:]) -> bool {
    s.text.clear(); s.entries.clear(); s.files.clear(); s.redirects.clear();
    var raw: u8[>..] = [];
    if read_file("build/site-examples/source-map/sources.json", 0, MAX_SOURCE_DATA + 1, raw) < 0 || raw.len > MAX_SOURCE_DATA { return false; }
    if sha256::hex(raw) != expected[..64] { return false; }
    var nodes: json::Node[>..] = []; var strings: u8[>..] = []; let root, error = json::parse(raw, nodes, strings);
    let version, valid = json::as_i64(json::member(root, "version"));
    if error.len > 0 || !valid || version != 2 { return false; }
    let entries = json::member(root, "examples"); guard entries else { return false; }
    match entries.val { Obj => {}, _ => { return false; } }
    let map, mapped = json::as_string(json::member(root, "map")); if !mapped { return false; }
    s.map = store(s, map);
    var payload_total: i64 = 0;
    var item = entries.first;
    while item {
        let payload, referenced = json::as_string(json::member(item, "payload"));
        let digest, hashed = json::as_string(json::member(item, "sha256"));
        if !valid_name(item.key) || !referenced || !hashed || payload != str("payloads/", item.key, ".json") || !valid_digest(digest) { return false; }
        var payload_bytes: u8[>..] = [];
        if read_file(str("build/site-examples/source-map/", payload), 0, MAX_PAYLOAD_DATA + 1, payload_bytes) < 0 || payload_bytes.len > MAX_PAYLOAD_DATA { return false; }
        payload_total += payload_bytes.len; if payload_total > MAX_SOURCE_DATA { return false; }
        if sha256::hex(payload_bytes) != digest { return false; }
        var payload_nodes: json::Node[>..] = []; var payload_strings: u8[>..] = [];
        let payload_root, payload_error = json::parse(payload_bytes, payload_nodes, payload_strings);
        if payload_error.len > 0 { return false; }
        let source, ok = json::as_string(json::member(payload_root, "source")); let info, good = json::as_string(json::member(payload_root, "info"));
        let aliases, aliased = json::as_string(json::member(payload_root, "aliases"));
        if !ok || !good { return false; }
        var entry = Entry { name: store(s, item.key), source: store(s, source), info: store(s, info), aliases: store(s, aliases), has_aliases: aliased, first: s.files.len, count: 0 };
        for old in s.entries { if view(s, old.name) == item.key { return false; } }
        let files = json::member(payload_root, "files"); guard files else { return false; }
        match files.val { Arr => {}, _ => { return false; } }
        var file = files.first;
        while file {
            let path, named = json::as_string(json::member(file, "path")); let bytes, valid = json::as_string(json::member(file, "bytes"));
            if !named || !valid { return false; }
            s.files.push(File { path: store(s, path), bytes: store(s, bytes) }); entry.count++; file .= file.next;
        }
        s.entries.push(entry); item .= item.next;
    }
    let redirects = json::member(root, "redirects"); guard redirects else { return false; }
    match redirects.val { Arr => {}, _ => { return false; } }
    var redirect = redirects.first;
    while redirect {
        let from, ok = json::as_string(json::member(redirect, "from")); let to, good = json::as_string(json::member(redirect, "to"));
        if !ok || !good { return false; }
        s.redirects.push(Redirect { from: store(s, from), to: store(s, to) }); redirect .= redirect.next;
    }
    var latest: u8[>..] = [];
    if !read_file("build/site-examples/source-map/revision.txt", latest) || latest != expected { return false; }
    s.revision.clear(); s.revision.append(expected); return true;
}
fn refresh() -> bool {
    var publication: u8[>..] = [];
    if read_file("source-generation", publication) && publication == "pending\n" { return loaded; }
    var revision: u8[>..] = [];
    if read_file("build/site-examples/source-map/revision.txt", 0, 66, revision) < 0 || !valid_revision(revision) { return loaded; }
    if loaded && ((use_first && first.revision == revision) || (!use_first && second.revision == revision)) { return true; }
    let accepted = if use_first { load(second, revision) } else { load(first, revision) };
    if accepted { use_first = !use_first; loaded = true; } return loaded;
}
fn find_entry(s: const Snapshot&, name: const u8[:]) -> i64 {
    for entry, i in s.entries { if view(s, entry.name) == name { return i; } } return -1;
}
fn field(s: const Snapshot&, name: const u8[:], kind: i32, out: u8[>..]&) -> bool {
    let i = find_entry(s, name); if i < 0 { return false; } let entry = s.entries[i];
    if kind == 2 && !entry.has_aliases { return false; }
    out.append(view(s, if kind == 0 { entry.source } else if kind == 1 { entry.info } else { entry.aliases })); return true;
}
fn source(name: const u8[:], out: u8[>..]&) -> bool {
    if !loaded && !refresh() { return false; } return if use_first { field(first, name, 0, out) } else { field(second, name, 0, out) };
}
fn info(name: const u8[:], out: u8[>..]&) -> bool {
    if !loaded && !refresh() { return false; } return if use_first { field(first, name, 1, out) } else { field(second, name, 1, out) };
}
fn aliases(name: const u8[:], out: u8[>..]&) -> bool {
    if !loaded && !refresh() { return false; } return if use_first { field(first, name, 2, out) } else { field(second, name, 2, out) };
}
fn map(out: u8[>..]&) {
    if !loaded && !refresh() { return; } if use_first { out.append(view(first, first.map)); } else { out.append(view(second, second.map)); }
}
fn redirect(s: const Snapshot&, path: u8[>..]&) {
    for item in s.redirects {
        let from = view(s, item.from);
        if path == from || (path.len == from.len + 1 && path[..from.len] == from && path[from.len] == '/') {
            var next: u8[>..] = []; next.append(view(s, item.to)); path.clear(); path.append(next); return;
        }
    }
}
fn canonical_example(path: u8[>..]&) {
    // Pin one accepted snapshot at request entry; all following methods share it.
    if !refresh() { return; } if use_first { redirect(first, path); } else { redirect(second, path); }
}
fn selected_file(s: const Snapshot&, name: const u8[:], index: i64, path: u8[>..]&, out: u8[>..]&) -> bool {
    let i = find_entry(s, name); if i < 0 || index < 0 || index >= s.entries[i].count { return false; }
    let file = s.files[s.entries[i].first + index]; path.append(view(s, file.path)); out.append(view(s, file.bytes)); return true;
}
fn file(name: const u8[:], index: i64, path: u8[>..]&, out: u8[>..]&) -> bool {
    if !loaded && !refresh() { return false; } return if use_first { selected_file(first, name, index, path, out) } else { selected_file(second, name, index, path, out) };
}
