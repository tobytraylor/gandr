// Render the repository README; keep the separate Source endpoint unchanged.
namespace project_readme;
import std;
import markdown from "../third_party/goose-markdown";

fn target(out: u8[>..]&, href: const u8[:]) {
    if href.len == 0 || href[0] == '#' || href[0] == '/' || find(href, ":") >= 0 {
        out.append(href); return;
    }
    if href == "docs/README.md" { out.append("/learn"); return; }
    for prefix in ["docs/learn/", "docs/reference/"] {
        if starts_with(href, prefix) {
            out.append(if prefix == "docs/learn/" { "/learn/" } else { "/reference/" });
            let fragment = find(href, "#");
            let path = if fragment >= 0 { href[..fragment] } else { href };
            if ends_with(path, "index.md") { out.append(path[prefix.len..path.len - 8]); }
            else if ends_with(path, ".md") { out.append(path[prefix.len..path.len - 3]); }
            else { out.append(path[prefix.len..]); }
            if fragment >= 0 { out.append(href[fragment..]); }
            return;
        }
    }
    out.append("https://github.com/tobytraylor/gandr/");
    out.append(if find(href, ".") < 0 || ends_with(href, "/") { "tree/main/" } else { "blob/main/" });
    out.append(href);
}

fn render(out: u8[>..]&, source: const u8[:]) {
    var html: u8[>..] = [];
    markdown::render_with(html, source, markdown::Options {
        anchors: true, tables: true, escape_html: true, ..
    });
    // Resolve only the renderer's link attributes. Code and source bytes stay
    // untouched, and relative repository files never resolve under /readme/.
    var at: i64 = 0;
    while at < html.len {
        let offset = find(html[at..], "href=\"");
        if offset < 0 { out.append(html[at..]); break; }
        let start = at + offset + 6;
        var end = start; while end < html.len && html[end] != '"' { end++; }
        out.append(html[at..start]); target(out, html[start..end]); at = end;
    }
}
