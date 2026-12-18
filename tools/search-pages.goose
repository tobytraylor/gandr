// Native search-content exporter. Canonical route discovery is filtered so
// only public Learn/Reference pages enter the index; examples, roadmap,
// source views and private/archive routes never do.
import std;
import os;
import json;
import routes from "../build/site_routes";

var records:      u8[>..] = "[";
var record_count: i64     = 0;
var documents:    u8[>..] = "[";

fn clean_text(out: u8[>..]&, value: const u8[:]) {
    var i: i64 = 0; var space: bool = false;
    while i < value.len {
        let c = value[i];
        if c == ' ' || c == '\n' || c == '\r' || c == '\t' { space = true; i++; continue; }
        if c == '&' {
            let end = find(value[i..], ";");
            if end > 0 && end <= 10 {
                let entity = value[i + 1..i + end];
                var decoded: bool = true;
                if entity == "amp" { if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } out.append("&"); }
                else if entity == "lt" { if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } out.append("<"); }
                else if entity == "gt" { if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } out.append(">"); }
                else if entity == "quot" || entity == "#34" { if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } out.push(34); }
                else if entity == "apos" || entity == "#39" { if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } out.push(39); }
                else if entity == "nbsp" { if out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } }
                else { decoded = false; }
                if decoded { space = false; i += end + 1; continue; }
            }
        }
        if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); }
        out.push(c); space = false; i++;
    }
    // Carry trailing prose whitespace across inline markup boundaries.
    if space && out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); }
}
fn boundary(out: u8[>..]&) { if out.len > 0 && out[out.len - 1] != ' ' { out.push(' '); } }
fn starts(value: const u8[:], prefix: const u8[:]) -> bool { return value.len >= prefix.len && value[..prefix.len] == prefix; }
fn tag_name(raw: const u8[:]) -> const u8[:] { var end: i64 = 0; while end < raw.len && raw[end] > 32 && raw[end] != '>' { end++; } return raw[..end]; }
fn ignored(value: const u8[:]) -> bool { return value == "nav" || value == "footer" || value == "script" || value == "style" || value == "pre" || value == "aside"; }
fn void_tag(value: const u8[:]) -> bool {
    for tag in ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"] { if value == tag { return true; } }
    return false;
}
fn player(value: const u8[:]) -> bool { return find(value, "class=\"docs-example-player\"") >= 0 || find(value, "data-example-player=") >= 0; }
fn heading(value: const u8[:]) -> bool { return value.len == 2 && value[0] == 'h' && value[1] >= '1' && value[1] <= '6'; }
fn block_tag(value: const u8[:]) -> bool { return value == "p" || value == "li" || value == "div" || value == "section" || value == "h1" || value == "h2" || value == "h3" || value == "h4" || value == "h5" || value == "h6"; }
fn attr(raw: const u8[:], name: const u8[:], out: u8[>..]&) -> bool {
    let marker = str(name, "=\""); let at = find(raw, marker); if at < 0 { return false; }
    let start = at + marker.len; let end = find(raw[start..], "\""); if end < 0 { return false; }
    out.append(raw[start..start + end]); return true;
}
fn extract(html: const u8[:], body: u8[>..]&, headings: u8[>..]&) {
    var i: i64 = 0; var text: i64 = 0; var article: i64 = 0; var skip: i64 = 0; var active: bool = false; var current: u8[>..] = []; var current_id: u8[>..] = [];
    while i < html.len {
        if html[i] != '<' { i++; continue; }
        if i > text && article > 0 && skip == 0 { let part = html[text..i]; clean_text(body, part); if active { clean_text(current, part); } }
        var end: i64 = i + 1; while end < html.len && html[end] != '>' { end++; }
        if end >= html.len { break; }
        let raw = html[i + 1..end]; var closing: bool = false; var token = raw;
        if token.len > 0 && token[0] == '/' { closing = true; token = token[1..]; }
        let name = tag_name(token);
        if !closing && name == "article" && find(token, "class=\"docs-content\"") >= 0 { article = 1; }
        else if article > 0 && !closing && (ignored(name) || player(token)) && !void_tag(name) { skip++; }
        else if article > 0 && skip > 0 && !closing && !void_tag(name) { skip++; }
        if !closing && article > 0 && skip == 0 && heading(name) { active = true; current.clear(); current_id.clear(); attr(token, "id", current_id); }
        if closing && skip > 0 { skip--; }
        if closing && article > 0 && skip == 0 && heading(name) && active {
            if headings.len > 1 { headings.push(','); }
            headings.append("{\"id\":"); json::format_string(headings, current_id); headings.append(",\"text\":"); var tail = current.len; while tail > 0 && current[tail - 1] == ' ' { tail--; } json::format_string(headings, current[..tail]); headings.append("}"); active = false;
        }
        if closing && article > 0 && skip == 0 && block_tag(name) { boundary(body); }
        if closing && name == "article" && article > 0 { article = 0; }
        i = end + 1; text = i;
    }
    if text < html.len && article > 0 && skip == 0 { clean_text(body, html[text..]); }
}
fn check_extractor() {
    let fixture = "<article class=\"docs-content\"><nav>sidebar</nav><h2 id=\"fixture-heading\">A &amp; π</h2><p>one</p><p>two &lt;ok&gt;</p><div class=\"docs-example-player\"><button>Preview</button><input type=\"text\"></div><aside>toc</aside><p>Use <code>refresh</code> now.</p></article>";
    var body: u8[>..] = []; var headings: u8[>..] = "["; extract(fixture, body, headings); headings.push(']');
    assert(body == "A & π one two <ok> Use refresh now. ");
    assert(headings == "[{\"id\":\"fixture-heading\",\"text\":\"A & π\"}]");
}

fn export_page(path: const u8[:]) {
    let id = page_routes::find(path);
    assert(id >= 0);
    var html:  u8[>..] = [];
    var image: u8[>..] = [];
    page_routes::html(id, html, image);
    var file: u8[>..] = [];
    format(file, "build/search/content/", record_count, ".html");
    assert(write_file(file, html));
    var body: u8[>..] = []; var headings: u8[>..] = "["; extract(html, body, headings); headings.push(']');
    if record_count > 0 { records.push(','); }
    records.append("{\"path\":"); json::format_string(records, path);
    records.append(",\"title\":"); json::format_string(records, page_routes::title(id));
    records.append(",\"htmlFile\":"); json::format_string(records, file);
    records.append(",\"sources\":[");
    for source in page_routes::source_count(id) {
        if source > 0 { records.push(','); }
        json::format_string(records, page_routes::source_file(id, source));
    }
    records.append("]}");
    record_count++;
    if documents.len > 1 { documents.push(','); }
    documents.append("{\"url\":"); json::format_string(documents, path); documents.append(",\"title\":"); json::format_string(documents, page_routes::title(id)); documents.append(",\"headings\":"); documents.append(headings); documents.append(",\"body\":"); json::format_string(documents, body); documents.push('}');
}
fn eligible(path: const u8[:]) -> bool {
    if path != "/learn" && !starts(path, "/learn/") && path != "/reference" && !starts(path, "/reference/") { return false; }
    if path == "/learn/examples" || starts(path, "/learn/examples/") { return false; }
    if starts(path, "/learn/private/") || starts(path, "/learn/archive/") || starts(path, "/learn/design/") || starts(path, "/learn/roadmap/") || starts(path, "/learn/source/") { return false; }
    return true;
}

fn main() {
    check_extractor();
    var manifest: u8[>..]         = []; assert(read_file("build/site_routes/manifest.json", manifest));
    var nodes:    json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(manifest, nodes, decoded); assert(error.len == 0);
    let routes = json::member(root, "routes"); assert(routes);
    var route = routes.first; while route { let path, ok = json::as_string(json::member(route, "path")); assert(ok); if eligible(path) { export_page(path); } route .= route.next; }
    assert(record_count > 0);
    records.append("]\n");
    assert(write_file("build/search/content/routes.json", records));
    documents.append("]\n");
    assert(write_file("build/search/content/documents.json", documents));
}
