// Deterministic SEARCH1 builder. Python/site orchestration may invoke this
// Goose executable, but it does not define a second configuration language.
import std;
import os;
import json;

fn fail(message: const u8[:]) { write_stderr(message); write_stderr("\n"); exit(2); }
fn clean(out: u8[>..]&, value: const u8[:]) { for c in value { if c == '\t' || c == '\n' || c == '\r' { out.push(' '); } else { out.push(c); } } }
fn safe_url(value: const u8[:]) -> bool { if value.len == 0 || value[0] != '/' { return false; } if value.len > 1 && value[1] == '/' { return false; } for c in value { if c < 32 || c == '\\' { return false; } } return true; }
fn lower(c: u8) -> u8 { if c >= 'A' && c <= 'Z' { return c + 32; } return c; }
fn word(c: u8) -> bool { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c >= 128; }
fn terms(out: u8[>..]&, value: const u8[:], id: i64, weight: i64) {
    var start: i64 = 0; var at: i64 = 0;
    while at <= value.len {
        if at == value.len || !word(value[at]) {
            if at > start { out.append("TERM\t"); for c in value[start..at] { out.push(lower(c)); } out.push('\t'); format(out, id); out.push('\t'); format(out, weight); out.push('\n'); }
            start = at + 1;
        }
        at++;
    }
}
fn main() {
    let argv = args(); if argv.len < 3 { fail("usage: search-build MANIFEST.json OUT.index"); }
    var input: u8[>..]         = []; if !read_file(argv[1], input) { fail("cannot read manifest"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let root, error = json::parse(input, nodes, decoded); if error.len > 0 { fail(error); }
    let version, ok = json::as_i64(json::member(root, "version")); if !ok || version != 1 { fail("manifest version must be 1"); }
    let docs = json::member(root, "documents"); if !docs { fail("documents must be an array"); }
    var output: u8[>..] = []; output.append("SEARCH2\n"); var item = docs.first; var count: i64 = 0;
    while item { if count >= 256 { fail("manifest exceeds 256 document limit"); } let url, url_ok = json::as_string(json::member(item, "url")); let title, title_ok = json::as_string(json::member(item, "title")); let body, body_ok = json::as_string(json::member(item, "body")); if !url_ok || !title_ok || !body_ok || !safe_url(url) { fail("document requires a safe absolute url, title and body"); }
        var duplicate: u8[>..] = []; duplicate.append("\t"); clean(duplicate, url); duplicate.append("\t"); if find(output, duplicate) >= 0 { fail("duplicate document url"); }
        var heading:   u8[>..] = []; let headings = json::member(item, "headings"); if headings { var h = headings.first; while h { let id, id_ok = json::as_string(json::member(h, "id")); let text, text_ok = json::as_string(json::member(h, "text")); if !id_ok || !text_ok { fail("heading requires string id and text"); } if heading.len > 0 { heading.push(' '); } if id.len > 0 { clean(heading, id); heading.push(':'); } clean(heading, text); h .= h.next; } }
        output.append("DOC\t"); format(output, count); output.push('\t'); clean(output, url); output.push('\t'); clean(output, title); output.push('\t'); clean(output, heading); output.push('\t'); clean(output, body); output.push('\n'); terms(output, title, count, 100); terms(output, heading, count, 50); terms(output, body, count, 10); count++; item .= item.next;
    }
    if count == 0 { fail("manifest documents must not be empty"); } if !write_file(argv[2], output) { fail("cannot write index"); } print(count);
}
