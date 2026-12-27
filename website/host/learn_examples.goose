// Website-only, bounded links/downloads for the canonical Learn curriculum.
// All paths come from a prepared allowlist; request paths never reach file IO.
namespace learn_examples;
import std;
import os;
import json;
import sha256 from "../../packages/compiler";
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;

struct Asset { url: i64, url_len: i64, data: i64 = 0, data_len: i64 = 0 }
struct Lesson { url: i64, url_len: i64, footer: i64 = 0, footer_len: i64 = 0 }
var assets:  Asset[>..]  = [];
var lessons: Lesson[>..] = [];
var bytes:   u8[>..]     = [];

fn string(node: json::Node?, key: const u8[:]) -> const u8[:] {
    let value, ok = json::as_string(json::member(node, key));
    assert(ok); return value;
}
fn safe_path(path: const u8[:], prefix: const u8[:]) -> bool {
    if !starts_with(path, prefix) || find(path, "..") >= 0 { return false; }
    for c in path { if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '/' || c == '.') { return false; } }
    return true;
}
fn escape(out: u8[>..]&, value: const u8[:]) {
    for c in value {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else if c == '"' { out.append("&quot;"); }
        else { out.push(c); }
    }
}
fn load_manifest(raw: const u8[:]) {
    assert(raw.len <= 2097152);
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let doc, error = json::parse(raw, nodes, decoded); assert(error.len == 0);
    let version, ok = json::as_i64(json::member(doc, "format")); assert(ok && version == 1);
    let listed = json::member(doc, "assets"); assert(listed); match listed.val { Arr => {}, _ => { assert(false); } }
    let pages = json::member(doc, "lessons"); assert(pages); match pages.val { Arr => {}, _ => { assert(false); } }
    var next_bytes:  u8[>..]    = [];
    var next_assets: Asset[>..] = []; var total: i64 = 0; var item = listed.first;
    while item {
        assert(next_assets.len < 256);
        let url = string(item, "url"); let file = string(item, "file"); let expected = string(item, "sha256");
        assert(safe_path(url, "/downloads/learn/") && ends_with(url, ".zip"));
        assert(safe_path(file, "build/learn-projects/") && ends_with(file, ".zip"));
        for old in next_assets { assert(next_bytes[old.url..old.url + old.url_len] != url); }
        var data: u8[>..] = []; assert(read_file(file, data) && data.len <= 262144);
        var asset = Asset { url: next_bytes.len, url_len: url.len }; next_bytes.append(url);
        asset.data = next_bytes.len; asset.data_len = data.len; next_bytes.append(data);
        let size, sized = json::as_i64(json::member(item, "bytes")); assert(sized && size == data.len);
        assert(sha256::hex(data) == expected); total += data.len; assert(total <= 16777216);
        next_assets.push(asset); item .= item.next;
    }
    var next_lessons: Lesson[>..] = []; item .= pages.first;
    while item {
        assert(next_lessons.len < 256);
        let url = string(item, "url"); assert(safe_path(url, "/"));
        for old in next_lessons { assert(next_bytes[old.url..old.url + old.url_len] != url); }
        var lesson = Lesson { url: next_bytes.len, url_len: url.len }; next_bytes.append(url);
        var footer: u8[>..] = [];
        let examples = json::member(item, "examples"); assert(examples); match examples.val { Arr => {}, _ => { assert(false); } }
        if examples.first {
            footer.append("<section class=\"learn-local-examples\" aria-label=\"Local lesson examples\"><h2>Local lesson examples</h2><p>These downloads use the same canonical files shown in this lesson. Runnable apps include commands to run from their numbered project folder; specialized source bundles are labeled.</p><ol>");
            var example = examples.first; var count: i64 = 0;
            while example {
                count++; assert(count <= 128);
                let download = string(example, "download"); var found = false;
                for asset in next_assets { if next_bytes[asset.url..asset.url + asset.url_len] == download { found = true; } }
                assert(found);
                footer.append("<li><a href=\""); escape(footer, download); footer.append("\">Download "); escape(footer, string(example, "title")); footer.append("</a> <small>("); let execution = string(example, "executionClass"); escape(footer, if execution == "gandr-project" { "runnable app" } else if execution == "native-goose" { "native Goose program" } else { "source bundle: requires its documented profile" }); footer.append(")</small><p>Project: <code>"); escape(footer, string(example, "project")); footer.append("</code></p></li>");
                example .= example.next;
            }
            footer.append("</ol></section>");
        }
        lesson.footer = next_bytes.len; lesson.footer_len = footer.len; next_bytes.append(footer);
        next_lessons.push(lesson); item .= item.next;
    }
    bytes = copy(next_bytes); assets = copy(next_assets); lessons = copy(next_lessons);
}
fn load_assets() {
    var raw: u8[>..] = [];
    assert(read_file("build/learn-projects/assets.json", raw));
    load_manifest(raw);
}
fn handle(id: i64, path: const u8[:]) -> bool {
    for asset in assets { if path == bytes[asset.url..asset.url + asset.url_len] { r_reply_type(id, 200, 5, bytes[asset.data..asset.data + asset.data_len]); return true; } }
    return false;
}
fn decorate(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    let normalized = if path.len > 1 && path[path.len - 1] == '/' { path[..path.len - 1] } else { path };
    for lesson in lessons {
        if bytes[lesson.url..lesson.url + lesson.url_len] != normalized || lesson.footer_len == 0 { continue; }
        let start = find(html, "class=\"docs-content\""); if start < 0 { break; }
        let relative = find(html[start..], "</article>"); if relative < 0 { break; }
        let end = start + relative; out.append(html[..end]); out.append(bytes[lesson.footer..lesson.footer + lesson.footer_len]); out.append(html[end..]); return;
    }
    out.append(html);
}
