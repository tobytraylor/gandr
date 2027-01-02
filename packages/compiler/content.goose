// Static Markdown -> shared GSX AST. No HTML strings or second renderer.
namespace content;
import std;
import os;
import json;
import common;
import parser;
import layouts;
import documentation;

struct Line { text: gs::Text, pos: i64 }
struct Meta { name: gs::Text, value: gs::Text, pos: i64, used: bool = false, typ: i32 = gs::STRING_TYPE }
var lines:     Line[>..] = [];
var metadata:  Meta[>..] = [];
var signature: u8[>..]   = [];
var routes_file = gs::Text {};
struct Link { file: gs::Text, path: gs::Text }
var route_links:   Link[>..] = [];
var original:      gs::Text  = gs::Text {};
var original_file: gs::Text  = gs::Text {};
var slots:         i64       = 0;
var schema_start:  i64       = 0;
var child_tree:    i64       = -1;
fn trim(s: const u8[:]) -> const u8[:] {
    var a: i64 = 0; var b = s.len;
    while a < b && (s[a] == ' ' || s[a] == '\t' || s[a] == '\r') { a++; }
    while b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r') { b--; }
    return s[a..b];
}
fn bad(message: const u8[:], pos: i64 = 0) {
    var line: i64 = 1; var column: i64 = 1;
    let bytes = gs::view(original);
    for i in min(pos, bytes.len) { if bytes[i] == '\n' { line++; column = 1; } else { column++; } }
    var out: u8[>..] = []; format(out, gs::view(original_file), ":", line, ":", column, ": ", message, "\n"); write_stderr(out); exit(1);
}
fn literal(out: u8[>..]&, bytes: const u8[:]) { out.push('{'); json::format_string(out, bytes); out.push('}'); }
fn load_links() {
    if routes_file.len == 0 { return; }
    var bytes: u8[>..] = []; if !read_file(gs::view(routes_file), bytes) { bad("cannot read content route map"); }
    format(signature, "\ncontent-links:", bytes.len, ":", bytes);
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let root, error = json::parse(bytes, nodes, decoded); if error.len > 0 { bad("invalid content route map"); }
    for key in ["routes", "aliases"] {
        let entries = json::member(root, key); if !entries { continue; } var item = entries.first;
        while item {
            let file, ok = json::as_string(json::member(item, "file")); let path, path_ok = json::as_string(json::member(item, "path"));
            if !ok || !path_ok { bad("invalid content route identity"); }
            route_links.push(Link { file: gs::store(file), path: gs::store(path) }); item .= item.next;
        }
    }
}
fn link_target(raw: const u8[:]) -> gs::Text {
    if raw.len == 0 || raw[0] == '/' || raw[0] == '#' || find(raw, ":") >= 0 || routes_file.len == 0 { return gs::store(raw); }
    let anchor = find(raw, "#"); let base = if anchor >= 0 { raw[..anchor] } else { raw };
    let file = gs::module_join(original_file, gs::store(base));
    for link in route_links { if gs::same(file, link.file) { return if anchor >= 0 { gs::cat(link.path, gs::store(raw[anchor..])) } else { link.path }; } }
    if ends_with(base, ".md") { bad(gs::view(gs::cat(gs::store("Markdown link has no website route: "), file))); }
    return gs::store(raw);
}
recursive fn inline_text(out: u8[>..]&, bytes: const u8[:], depth: i64 = 0) {
    if depth > 32 { bad("Markdown inline nesting exceeds 32"); }
    var i: i64 = 0; var start: i64 = 0;
    while i < bytes.len {
        var end: i64 = -1; var width: i64 = 0; var tag: const u8[:] = "";
        if bytes[i] == '`' { width = 1; tag = "code"; }
        else if i + 1 < bytes.len && bytes[i..i + 2] == "**" { width = 2; tag = "strong"; }
        else if bytes[i] == '*' { width = 1; tag = "em"; }
        if width > 0 {
            var j = i + width;
            while j + width <= bytes.len { if bytes[j..j + width] == bytes[i..i + width] { end = j; break; } j++; }
            if end >= 0 {
                literal(out, bytes[start..i]); format(out, "<", tag, ">");
                if tag == "code" { literal(out, bytes[i + width..end]); }
                else { inline_text(out, bytes[i + width..end], depth + 1); }
                format(out, "</", tag, ">"); i = end + width; start = i; continue;
            }
        }
        if bytes[i] == '[' {
            var close = i + 1; while close < bytes.len && bytes[close] != ']' { close++; }
            if close + 1 < bytes.len && bytes[close + 1] == '(' {
                var stop = close + 2; var parentheses: i64 = 0;
                while stop < bytes.len { if bytes[stop] == '(' { parentheses++; } else if bytes[stop] == ')' { if parentheses == 0 { break; } parentheses--; } stop++; }
                if stop < bytes.len {
                    literal(out, bytes[start..i]); out.append("<a href="); json::format_string(out, gs::view(link_target(bytes[close + 2..stop]))); out.push('>');
                    inline_text(out, bytes[i + 1..close], depth + 1); out.append("</a>"); i = stop + 1; start = i; continue;
                }
            }
        }
        i++;
    }
    literal(out, bytes[start..]);
}
fn slug(bytes: const u8[:]) -> gs::Text {
    var out: u8[>..] = []; var dash = false;
    for c in bytes {
        var x = c; if c >= 'A' && c <= 'Z' { x = c + 32; }
        if gs::name_char(x) { if dash && out.len > 0 { out.push('-'); } out.push(x); dash = false; }
        else { dash = true; }
    }
    if out.len == 0 { out.append("section"); }
    return gs::store(out);
}
fn split_lines() {
    var i: i64 = 0;
    while i < gs::source.len {
        let start = i; while i < gs::source.len && gs::source[i] != '\n' { i++; }
        lines.push(Line { text: gs::store(gs::source[start..i]), pos: start }); i++;
    }
}
fn frontmatter() -> i64 {
    if lines.len == 0 || !gs::eq(lines[0].text, "---") { bad("Markdown requires --- frontmatter for its typed layout"); }
    var i: i64 = 1;
    while i < lines.len {
        let row = lines[i]; let bytes = trim(gs::view(row.text)); i++;
        if bytes == "---" { return i; }
        if bytes.len == 0 { continue; }
        let colon = find(bytes, ":");
        if colon <= 0 { bad("frontmatter requires flat key: value fields", row.pos); }
        let key = trim(bytes[..colon]); let value = trim(bytes[colon + 1..]);
        for c, j in key { if !gs::name_char(c) || (j == 0 && !gs::name_start(c)) { bad("invalid frontmatter field name", row.pos); } }
        for m in metadata { if gs::eq(m.name, key) { bad("duplicate frontmatter field", row.pos); } }
        if value.len == 0 { bad("frontmatter value must be an explicit scalar", row.pos); }
        var text = gs::store(value); var typ: i32 = gs::STRING_TYPE;
        if value[0] == '"' {
            var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let parsed, error = json::parse(value, nodes, scratch);
            let decoded, ok = json::as_string(parsed); if error.len > 0 || !ok { bad("invalid quoted frontmatter string", row.pos); } text = gs::store(decoded);
        } else if value == "true" || value == "false" { typ = gs::BOOL_TYPE; }
        else if value[0] == '-' || (value[0] >= '0' && value[0] <= '9') { let number, ok = parse_int(value); if !ok { bad("frontmatter integer must be a decimal literal", row.pos); } typ = gs::INT_TYPE; }
        else if value == "null" || value[0] == '[' || value[0] == '{' || value[0] == '\'' || value[0] == '|' || value[0] == '>' || value[0] == '&' || value[0] == '*' || value[0] == '!' { bad("frontmatter supports plain or double-quoted strings, bare booleans and decimal integers only", row.pos); }
        metadata.push(Meta { name: gs::store(key), value: text, pos: row.pos, typ: typ });
    }
    bad("unterminated Markdown frontmatter"); return 0;
}
fn table_cells(row: const u8[:], ends: i64[>..]&) {
    ends.clear();
    if row.len < 2 || row[0] != '|' || row[row.len - 1] != '|' { return; }
    var escaped = false;
    for c, i in row {
        if i > 0 && c == '|' && !escaped { ends.push(i); }
        escaped = c == '\\' && !escaped;
    }
    if ends.len > 0 && ends[ends.len - 1] != row.len - 1 { ends.clear(); }
}
fn table_delimiter(row: const u8[:], ends: const i64[:]) -> bool {
    var start = 1;
    for end in ends {
        let cell = trim(row[start..end]); start = end + 1;
        if cell.len == 0 { return false; }
        for c in cell { if c != '-' { return false; } }
    }
    return ends.len > 0;
}
fn table_row(out: u8[>..]&, row: const u8[:], ends: const i64[:], tag: const u8[:]) {
    var start = 1;
    out.append("<tr>");
    for end in ends {
        var cell: u8[>..] = [];
        var i = start;
        while i < end {
            if row[i] == '\\' && i + 1 < end && row[i + 1] == '|' { i++; }
            cell.push(row[i]); i++;
        }
        format(out, "<", tag, ">"); inline_text(out, trim(cell)); format(out, "</", tag, ">");
        start = end + 1;
    }
    out.append("</tr>");
}
fn nonblank(first: i64) -> i64 {
    var i = first;
    while i < lines.len && trim(gs::view(lines[i].text)).len == 0 { i++; }
    return i;
}
fn output_after(first: i64) -> i64 {
    let label = nonblank(first);
    if label == lines.len || trim(gs::view(lines[label].text)) != "**Output**" { return -1; }
    let output = nonblank(label + 1);
    if output == lines.len { return -1; }
    let row = trim(gs::view(lines[output].text));
    return if starts_with(row, "<!-- gandr:example ") || documentation::fence_width(row) > 0 { label } else { -1 };
}
fn ordered_item(row: const u8[:]) -> i64 {
    var i: i64 = 0;
    while i < row.len && i < 9 && row[i] >= '0' && row[i] <= '9' { i++; }
    return if i > 0 && i + 1 < row.len && row[i] == '.' && (row[i + 1] == ' ' || row[i + 1] == '\t') { i + 2 } else { 0 };
}
fn list_item(row: const u8[:], ordered: bool) -> i64 {
    return if ordered { ordered_item(row) } else if starts_with(row, "- ") { 2 } else { 0 };
}
fn markdown_list(out: u8[>..]&, first: i64, ordered: bool) -> i64 {
    let tag = if ordered { "ol" } else { "ul" };
    format(out, "<", tag);
    if ordered {
        let row = trim(gs::view(lines[first].text));
        let start = row[..ordered_item(row) - 2];
        if start != "1" { format(out, " start=\"", start, "\""); }
    }
    out.push('>');
    var i = first;
    while i < lines.len {
        let row = trim(gs::view(lines[i].text));
        let marker = list_item(row, ordered);
        if marker == 0 { break; }
        var item: u8[>..] = []; item.append(trim(row[marker..])); i++;
        while i < lines.len {
            let raw = gs::view(lines[i].text); let line = trim(raw);
            if line.len == 0 || list_item(line, true) > 0 || list_item(line, false) > 0 { break; }
            var indent: i64 = 0;
            while indent < raw.len && raw[indent] == ' ' { indent++; }
            if indent < marker { break; }
            item.push(' '); item.append(line); i++;
        }
        out.append("<li>"); inline_text(out, item); out.append("</li>");
    }
    format(out, "</", tag, ">");
    return i;
}
fn markdown(first: i64) -> gs::Text {
    var out:      u8[>..]       = []; out.append("fn MarkdownBody() { return (<div class=\"markdown-body\">");
    var headings: gs::Text[>..] = [];
    var i = first; var paragraph: u8[>..] = [];
    var output_label = -1;
    var output_panel = false;
    var header_cells: i64[>..] = [];
    var row_cells: i64[>..] = [];
    while i <= lines.len {
        let bytes = if i < lines.len { trim(gs::view(lines[i].text)) } else { "" };
        table_cells(bytes, header_cells);
        let separator = if header_cells.len > 0 && i + 1 < lines.len { trim(gs::view(lines[i + 1].text)) } else { "" };
        table_cells(separator, row_cells);
        let table = header_cells.len == row_cells.len && table_delimiter(separator, row_cells);
        let ordered = ordered_item(bytes) > 0;
        let list = ordered || list_item(bytes, false) > 0;
        let special = table || list || bytes.len == 0 || starts_with(bytes, "#") || documentation::fence_width(bytes) > 0 || starts_with(bytes, ":::example ") || starts_with(bytes, "<!--") || starts_with(bytes, "<a id=\"");
        if special && paragraph.len > 0 { out.append("<p>"); inline_text(out, paragraph); out.append("</p>"); paragraph.clear(); }
        if i == lines.len { break; }
        if bytes.len == 0 { i++; continue; }
        if list { i = markdown_list(out, i, ordered); continue; }
        if i == output_label {
            out.append("<div class=\"docs-cli-output\"><div class=\"docs-cli-label\">Output</div>");
            output_panel = true; i++; continue;
        }
        if table {
            out.append("<div class=\"docs-table-scroll\"><table><thead>");
            table_row(out, bytes, header_cells, "th");
            out.append("</thead><tbody>"); i += 2;
            while i < lines.len {
                let row = trim(gs::view(lines[i].text));
                table_cells(row, row_cells);
                if row_cells.len != header_cells.len { break; }
                table_row(out, row, row_cells, "td"); i++;
            }
            out.append("</tbody></table></div>"); continue;
        }
        if starts_with(bytes, "<a id=\"") && ends_with(bytes, "\"></a>") {
            let id = bytes[7..bytes.len - 6]; if id.len == 0 { bad("empty Markdown anchor", lines[i].pos); }
            for c in id { if !gs::name_char(c) && c != '-' && c != '.' { bad("unsupported Markdown anchor", lines[i].pos); } }
            out.append("<a id="); json::format_string(out, id); out.append("></a>"); i++; continue;
        }
        if starts_with(bytes, "<!-- gandr:example ") {
            let start = lines[i].pos;
            if !ends_with(bytes, " -->") { bad("documentation annotation must close on the same line", start); }
            let raw = bytes[19..bytes.len - 4];
            var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
            let meta, error = json::parse(raw, doc, decoded); if error.len > 0 { bad("invalid documentation example metadata", start); }
            let ref, has_ref = json::as_string(json::member(meta, "ref"));
            var name = gs::store(ref);
            if !has_ref {
                let id, ok = json::as_string(json::member(meta, "id")); if !ok { bad("documentation annotation needs ref or id", start); }
                var symbol: u8[>..] = []; symbol.append("DocBlock_"); for c in id { symbol.push(if c == '-' { '_' } else { c }); } name = gs::store(symbol);
            }
            let kind, has_kind = json::as_string(json::member(meta, "kind"));
            if has_kind && kind != "illustration" { bad("unknown documentation enhancement kind", start); }
            let illustration = has_kind && kind == "illustration";
            let expected = documentation::component_code(name);
            var actual: gs::Text[>..] = []; var closed = false; i++;
            while i < lines.len {
                let row = trim(gs::view(lines[i].text));
                if row == "<!-- /gandr:example -->" { closed = true; i++; break; }
                let width = documentation::fence_width(row);
                if width == 0 { i++; continue; }
                let marker = row[0]; var code: u8[>..] = []; var end = false; i++;
                while i < lines.len {
                    let close = trim(gs::view(lines[i].text));
                    if documentation::fence_width(close) >= width && close[0] == marker && trim(close[documentation::fence_width(close)..]).len == 0 { end = true; i++; break; }
                    code.append(gs::view(lines[i].text)); code.push('\n'); i++;
                }
                if !end { bad("unterminated documentation example fence", start); }
                actual.push(gs::store(code));
            }
            if !closed { bad("documentation example needs <!-- /gandr:example -->", start); }
            if !illustration && actual.len != expected.len { bad("documentation fence count differs from its registered example; run gsdoc sync", start); }
            for code, index in actual { if !illustration && !documentation::same_code(gs::view(code), gs::view(expected[index])) { bad("documentation code differs from its source; run gsdoc sync", start); } }
            if !illustration { documentation::use_authored_code(name, actual, original_file, original, start); }
            let display = gs::component_index(name); let code = gs::eq(gs::nodes[gs::components[display].tree].text, "code");
            if output_panel && !code { bad("documentation output needs a code display", start); }
            if code {
                if !output_panel { output_label = output_after(i); }
                if !output_panel && output_label >= 0 { out.append("<div class=\"docs-cli-example\">"); }
                out.append("<pre class=\"docs-code\">");
            }
            format(out, "<", gs::view(name), " />");
            if code { out.append("</pre>"); }
            if output_panel { out.append("</div></div>"); output_panel = false; output_label = -1; }
            continue;
        }
        if starts_with(bytes, "<!--") {
            while i < lines.len { let row = gs::view(lines[i].text); i++; if find(row, "-->") >= 0 { break; } }
            continue;
        }
        if documentation::fence_width(bytes) > 0 {
            let width = documentation::fence_width(bytes); let marker = bytes[0];
            let language = trim(bytes[width..]); for c in language { if !gs::name_char(c) && c != '-' { bad("unsupported code fence language", lines[i].pos); } }
            let start = lines[i].pos; i++; var code: u8[>..] = []; var closed = false;
            while i < lines.len { let row = trim(gs::view(lines[i].text)); let n = documentation::fence_width(row); if n >= width && row[0] == marker && trim(row[n..]).len == 0 { closed = true; i++; break; } code.append(gs::view(lines[i].text)); code.push('\n'); i++; }
            if !closed { bad("unterminated Markdown code fence", start); }
            if !output_panel { output_label = output_after(i); }
            if !output_panel && output_label >= 0 { out.append("<div class=\"docs-cli-example\">"); }
            out.append("<pre class=\"docs-code\"><code class="); json::format_string(out, gs::view(gs::cat(gs::store("language-"), gs::store(language)))); out.push('>'); literal(out, code); out.append("</code></pre>");
            if output_panel { out.append("</div></div>"); output_panel = false; output_label = -1; }
            continue;
        }
        if starts_with(bytes, ":::example ") {
            let name = trim(bytes[11..]); if name.len == 0 { bad("example directive requires a component", lines[i].pos); }
            for c, j in name { if !gs::name_char(c) || (j == 0 && !gs::name_start(c)) { bad("invalid example component", lines[i].pos); } }
            let component = gs::component_index(gs::store(name));
            if component < 0 { bad("example directive must reference an included source-backed component", lines[i].pos); }
            let tree = gs::nodes[gs::components[component].tree];
            var player = false;
            if gs::eq(tree.text, "div") && ends_with(name, "Player") {
                var cursor = tree.attrs.head;
                while cursor >= 0 { let attr = gs::nodes[gs::edges[cursor].value]; if gs::eq(attr.text, "data-example-player") && attr.a >= 0 && gs::nodes[attr.a].kind == gs::STRING { let display = gs::component_index(gs::nodes[attr.a].text); if display >= 0 && gs::eq(gs::nodes[gs::components[display].tree].text, "code") { player = true; } } cursor = gs::edges[cursor].next; }
            }
            if player { format(out, "<", name, " />"); }
            else { if !gs::eq(tree.text, "code") { bad("static example directive requires a code-display component or source-backed Player", lines[i].pos); } format(out, "<pre class=\"docs-code\"><", name, " /></pre>"); }
            i++; continue;
        }
        if bytes[0] == '#' {
            var level: i64 = 0; while level < bytes.len && bytes[level] == '#' { level++; }
            if level > 6 || level == bytes.len || bytes[level] != ' ' { bad("heading requires one to six # followed by a space", lines[i].pos); }
            let heading = trim(bytes[level + 1..]); let id = slug(heading);
            for existing in headings { if gs::same(existing, id) { bad("duplicate generated heading anchor", lines[i].pos); } }
            headings.push(id);
            format(out, "<h", level, " id="); json::format_string(out, gs::view(id)); out.push('>'); inline_text(out, heading); format(out, "</h", level, ">"); i++; continue;
        }
        if paragraph.len > 0 { paragraph.push(' '); } paragraph.append(bytes); i++;
    }
    out.append("</div>); }\n"); return gs::store(out);
}
fn set_source(file: gs::Text, bytes: gs::Text) {
    gs::filename.clear(); gs::filename.append(gs::view(file)); gs::source.clear();
    let data = gs::view(bytes); var i: i64 = 0;
    while i < data.len { if data[i] == '\r' { gs::source.push('\n'); i++; if i < data.len && data[i] == '\n' { i++; } } else { gs::source.push(data[i]); i++; } }
    gs::position = 0; gs::validate_utf8();
}
recursive fn substitute(id: i64, depth: i64 = 0) -> i64 {
    if depth > 256 { gs::fail("content template nesting limit exceeded"); }
    let n = gs::nodes[id];
    if n.kind == gs::STRING || n.kind == gs::NUM || n.kind == gs::BOOL || n.kind == gs::TEXT { return id; }
    if n.kind == gs::INTERPOLATION && gs::nodes[n.a].kind == gs::NAME && gs::eq(gs::nodes[n.a].text, "children") { slots++; return child_tree; }
    if n.kind == gs::MEMBER && gs::nodes[n.a].kind == gs::NAME && gs::eq(gs::nodes[n.a].text, "page") {
        var declared = false;
        for record in gs::records[schema_start..] {
            var p = record.fields.head; while p >= 0 { let field = gs::nodes[gs::edges[p].value]; if gs::same(field.text, n.text) { declared = true; } p = gs::edges[p].next; }
        }
        if !declared { gs::fail("template reads undeclared frontmatter field"); }
        for m in metadata { if gs::same(m.name, n.text) { return gs::node(gs::Node { kind: if m.typ == gs::BOOL_TYPE { gs::BOOL } else if m.typ == gs::INT_TYPE { gs::NUM } else { gs::STRING }, text: m.value, a: if m.typ == gs::BOOL_TYPE && gs::eq(m.value, "true") { 1 } else { 0 } }); } }
        gs::fail("missing template metadata");
    }
    if n.kind == gs::NAME && (gs::eq(n.text, "children") || gs::eq(n.text, "page")) { gs::fail("static content inputs require {children} placement or page.field access"); }
    if n.a >= 0 { gs::nodes[id].a = substitute(n.a, depth + 1); }
    if n.b >= 0 { gs::nodes[id].b = substitute(n.b, depth + 1); }
    if n.c >= 0 { gs::nodes[id].c = substitute(n.c, depth + 1); }
    var p = n.list.head; while p >= 0 { let next = gs::edges[p].next; gs::edges[p].value = substitute(gs::edges[p].value, depth + 1); p = next; }
    p = n.attrs.head; while p >= 0 { let next = gs::edges[p].next; gs::edges[p].value = substitute(gs::edges[p].value, depth + 1); p = next; }
    return id;
}
fn prepare(layouts: const gs::Text[:], root: gs::Text) {
    if layouts.len == 0 { gs::fail("Markdown routes require a matching GSX layout"); }
    if layouts.len > 32 || gs::source.len > 1024 * 1024 { gs::fail("static content exceeds 32 layouts or 1 MiB source limit"); }
    original = gs::store(gs::source); original_file = gs::store(gs::filename);
    format(signature, "markdown-content-v1\n", gs::source.len, ":", gs::source);
    load_links(); split_lines(); let first = frontmatter(); let body = markdown(first);
    let before = gs::components.len; set_source(original_file, body); gs::parse();
    let body_index = before; child_tree = gs::components[body_index].tree;
    var index = layouts.len;
    while index > 0 {
        index--; let file = layouts[index]; var bytes: u8[>..] = [];
        if !read_file(gs::view(file), bytes) { gs::fail("cannot read content layout"); }
        format(signature, "\n", bytes.len, ":", bytes); let text = gs::store(bytes);
        schema_start = gs::records.len; let components = gs::components.len;
        set_source(file, text); gs::content_mode = true; gs::parse(); gs::content_mode = false;
        if gs::components.len == components + 1 && gs::records.len == schema_start {
            child_tree = route_layouts::attach(route_layouts::adopt(components, index), child_tree);
            gs::route_layout_count++; continue;
        }
        if gs::components.len != components + 1 || gs::records.len != schema_start + 1 { gs::fail("content layout requires one metadata struct and fn Layout(children: Children, page: Metadata)"); }
        let layout = gs::components[components];
        if !gs::eq(layout.name, "Layout") || layout.props.count != 2 || layout.declarations.count != 0 { gs::fail("content layouts require static fn Layout(children: Children, page: Metadata)"); }
        let a = gs::nodes[gs::edges[layout.props.head].value]; let b = gs::nodes[gs::edges[gs::edges[layout.props.head].next].value];
        if !gs::eq(a.text, "children") || a.a != gs::CHILDREN_TYPE || !gs::eq(b.text, "page") || b.a != gs::RECORD_BASE + schema_start { gs::fail("content layouts require children: Children then page: the declared metadata struct"); }
        let schema = gs::records[schema_start]; var p = schema.fields.head;
        while p >= 0 {
            let field = gs::nodes[gs::edges[p].value];
            var found = false;
            for &m in metadata { if gs::same(m.name, field.text) { found = true; m.used = true; if m.typ != field.a { if field.a == gs::STRING_TYPE { bad(gs::view(gs::cat(gs::store("frontmatter field requires string: "), field.text)), m.pos); } else { bad(gs::view(gs::cat(gs::store("frontmatter field type mismatch for "), field.text)), m.pos); } } } }
            if !found { bad(gs::view(gs::cat(gs::store("missing required frontmatter field "), field.text, gs::store(" declared in "), file))); }
            p = gs::edges[p].next;
        }
        slots = 0; child_tree = substitute(layout.tree);
        if slots != 1 { gs::fail("content layout must place {children} exactly once"); }
        gs::components.resize(components); gs::records.resize(schema_start);
    }
    for m in metadata { if !m.used { bad("unknown frontmatter field", m.pos); } }
    gs::components[body_index].name = root; gs::components[body_index].tree = child_tree;
    set_source(original_file, original);
}
