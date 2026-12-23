// Website-only search metadata, derived from the canonical discovered routes.
import std;
import os;
import json;
import text from "../../packages/runtime/tasks/third_party/goose_text";
import common from "../../packages/compiler";
import url from "../../packages/routing/query/third_party/goose-url";
namespace g = gs;

const ORIGIN = "https://gandr.dev";
fn visible(path: const u8[:]) -> bool {
    if path == "/" { return true; }
    // /samples is a compatibility alias for the first sample.
    if path == "/samples" { return false; }
    for root in ["/source", "/demos", "/apps", "/docs", "/examples", "/performance", "/404"] {
        if path == root || (starts_with(path, root) && path.len > root.len && path[root.len] == '/') { return false; }
    }
    return !starts_with(path, "/_");
}
fn location(out: u8[>..]&, path: const u8[:]) {
    out.append(ORIGIN);
    var at: i64 = 0;
    while at < path.len {
        if path[at] == '/' { out.push('/'); at++; continue; }
        let start = at; while at < path.len && path[at] != '/' { at++; }
        if !url::percent_encode(path[start..at], out) { g::fail("sitemap URL exceeds the URI encoding bound"); }
    }
}
fn write_changed(path: const u8[:], bytes: const u8[:]) {
    var previous: u8[>..] = [];
    if read_file(path, previous) && previous == bytes { return; }
    if !write_file_atomic(path, bytes) { g::fail("cannot write website search metadata"); }
}
fn main() {
    let argv = args(); if argv.len != 3 { g::fail("usage: website-sitemap ROUTE_PLAN OUTPUT_DIRECTORY"); }
    var input: u8[>..]         = []; if !read_file(argv[1], input) { g::fail("cannot read sitemap route plan"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let document, error = json::parse(input, nodes, decoded);
    if error.len > 0 { g::fail("invalid sitemap route plan"); }
    let routes = json::member(document, "routes"); guard routes else { g::fail("sitemap route plan has no routes"); }
    match routes.val { Arr => {}, _ => { g::fail("sitemap routes must be an array"); } }
    var pages: g::Text[>..] = [g::store("/"), g::store("/readme")];
    var item = routes.first;
    while item {
        let path, ok = json::as_string(json::member(item, "path"));
        if !ok || path.len == 0 || path[0] != '/' || starts_with(path, "//") { g::fail("invalid sitemap route path"); }
        for c in path { if c < 0x20 || c == '?' || c == '#' || c == '\\' { g::fail("invalid sitemap route path"); } }
        if visible(path) {
            var duplicate = false; for page in pages { if g::eq(page, path) { duplicate = true; break; } }
            if !duplicate { pages.push(g::store(path)); }
        }
        item .= item.next;
    }
    sort(pages) { a, b => compare(g::view(a), g::view(b)) < 0 };
    var xml: u8[>..] = [];
    xml.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n");
    for page in pages { xml.append("  <url><loc>"); location(xml, g::view(page)); xml.append("</loc></url>\n"); }
    xml.append("</urlset>\n");
    var path:   u8[>..] = []; format(path, argv[2], "/sitemap.xml"); write_changed(path, xml);
    var robots: u8[>..] = []; robots.append("User-agent: *\nAllow: /\nDisallow: /_gsx/\nDisallow: /_gandr/\nDisallow: /_docs/\nDisallow: /__gandr\nDisallow: /source/\nDisallow: /demos/\n\nSitemap: "); robots.append(ORIGIN); robots.append("/sitemap.xml\n");
    path.clear(); format(path, argv[2], "/robots.txt"); write_changed(path, robots);
}
