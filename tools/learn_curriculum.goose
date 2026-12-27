// Extract the canonical Learn curriculum from DocsSidebar's parsed GSX tree.
// This intentionally consumes the compiler parser AST rather than maintaining
// a second, regex-based interpretation of website/components.gsx.
import std;
import os;
import json;
import text from "../packages/runtime/tasks/third_party/goose_text";
import guide_data from "../build/compiler-guides";
import common from "../packages/compiler";
import common.parser;
import common.modules;
import common.gsxc;
import syntax from "../packages/highlight";

struct Lesson { title: gs::Text, url: gs::Text, source: gs::Text, slug: gs::Text }
struct Group { title: gs::Text, slug: gs::Text, lesson_start: i64 = 0, lesson_count: i64 = 0 }
struct Section { title: gs::Text, slug: gs::Text, group_start: i64 = 0, group_count: i64 = 0 }
var sections:  Section[>..]  = [];
var groups:    Group[>..]    = [];
var lessons:   Lesson[>..]   = [];
var seen_urls: gs::Text[>..] = [];
recursive fn find_nav(id: i64) -> i64 {
    if id < 0 { return -1; } let n = gs::nodes[id]; if n.kind == gs::ELEMENT && gs::eq(n.text, "nav") && gs::eq(attr(id, "aria-label"), "Learn topics") { return id; }
    var edge = n.list.head; while edge >= 0 { let found = find_nav(gs::edges[edge].value); if found >= 0 { return found; } edge = gs::edges[edge].next; } return -1;
}

fn attr(id: i64, name: const u8[:]) -> gs::Text {
    var edge = gs::nodes[id].attrs.head;
    while edge >= 0 {
        let item = gs::nodes[gs::edges[edge].value];
        if gs::eq(item.text, name) && item.a >= 0 && gs::nodes[item.a].kind == gs::STRING { return gs::nodes[item.a].text; }
        edge = gs::edges[edge].next;
    }
    return gs::Text {};
}

recursive fn append_literal(id: i64, depth: i64, out: u8[>..]&) {
    if id < 0 || depth > 32 { gs::fail("Learn sidebar label is not a bounded literal"); }
    let n = gs::nodes[id];
    if n.kind == gs::TEXT || n.kind == gs::STRING { out.append(gs::view(n.text)); return; }
    if n.kind == gs::FRAGMENT || n.kind == gs::ELEMENT {
        var edge = n.list.head;
        while edge >= 0 { append_literal(gs::edges[edge].value, depth + 1, out); edge = gs::edges[edge].next; }
        return;
    }
    gs::fail("Learn sidebar labels must be static text");
}
fn literal_text(id: i64) -> gs::Text { var out: u8[>..] = []; append_literal(id, 0, out); return gs::store(out); }

fn starts_with(t: gs::Text, prefix: const u8[:]) -> bool {
    let bytes = gs::view(t); return bytes.len >= prefix.len && bytes[..prefix.len] == prefix;
}

fn existing_doc(base: gs::Text) -> gs::Text {
    var bytes: u8[>..] = [];
    if read_file(gs::view(base), bytes) { return base; }
    let markdown = gs::cat(base, gs::store(".md")); bytes.clear();
    if read_file(gs::view(markdown), bytes) { return markdown; }
    let index = gs::cat(base, gs::store("/index.md")); bytes.clear();
    return if read_file(gs::view(index), bytes) { index } else { gs::Text {} };
}

fn slug(text: gs::Text) -> gs::Text {
    var out: u8[>..] = []; var dash = false;
    for c in gs::view(text) {
        if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') { out.push(c); dash = false; }
        else if c >= 'A' && c <= 'Z' { out.push(c + 32); dash = false; }
        else if !dash && out.len > 0 { out.push('-'); dash = true; }
    }
    while out.len > 0 && out[out.len - 1] == '-' { out.pop(); }
    return gs::store(out);
}

fn child_summary(id: i64) -> gs::Text {
    var edge = gs::nodes[id].list.head;
    while edge >= 0 {
        let child = gs::edges[edge].value; let n = gs::nodes[child];
        if n.kind == gs::ELEMENT && gs::eq(n.text, "summary") { return literal_text(child); }
        edge = gs::edges[edge].next;
    }
    gs::fail("Learn navigation details group has no summary"); return gs::Text {};
}

fn add_lesson(group: Group&, id: i64) {
    let n = gs::nodes[id];
    if n.kind != gs::ELEMENT || !gs::eq(n.text, "a") { return; }
    let url = attr(id, "href"); if url.len == 0 { gs::fail("Learn navigation link has no href"); }
    if !(starts_with(url, "/learn") || starts_with(url, "/extensions") || gs::eq(url, "/tools")) { gs::fail("unsupported route in Learn navigation"); }
    for old in seen_urls { if gs::same(old, url) { gs::fail("duplicate route in Learn navigation"); } }
    seen_urls.push(url);
    let title = literal_text(id); var source = gs::Text {};
    if gs::eq(url, "/learn") { source = gs::store("docs/learn/index.md"); }
    else if starts_with(url, "/learn/contributing/") { source = existing_doc(gs::cat(gs::store("docs/contributing/"), gs::store(gs::view(url)[20..]), gs::store(".md"))); }
    else if starts_with(url, "/learn/") { source = existing_doc(gs::cat(gs::store("docs/learn/"), gs::store(gs::view(url)[7..]), gs::store(".md"))); }
    else if starts_with(url, "/extensions/") { source = existing_doc(gs::cat(gs::store("docs/"), gs::store(gs::view(url)[1..]))); }
    lessons.push(Lesson { title: title, url: url, source: source, slug: slug(title) }); group.lesson_count++;
}

recursive fn collect_anchors(id: i64, group: Group&) {
    let n = gs::nodes[id]; if n.kind != gs::ELEMENT { return; }
    if gs::eq(n.text, "a") { add_lesson(group, id); return; }
    if gs::eq(n.text, "details") { return; }
    var edge = n.list.head; while edge >= 0 { collect_anchors(gs::edges[edge].value, group); edge = gs::edges[edge].next; }
}

recursive fn details_children(id: i64, out: i64[>..]&) {
    var edge = gs::nodes[id].list.head;
    while edge >= 0 {
        let child = gs::edges[edge].value; let n = gs::nodes[child];
        if n.kind == gs::ELEMENT && gs::eq(n.text, "details") { out.push(child); }
        else if n.kind == gs::ELEMENT { details_children(child, out); }
        edge = gs::edges[edge].next;
    }
}

fn make_group(detail: i64, title: gs::Text) -> Group {
    var result = Group { title: title, slug: slug(title), lesson_start: lessons.len };
    var nested: i64[>..] = []; details_children(detail, nested);
    if nested.len > 0 { return result; }
    var edge = gs::nodes[detail].list.head;
    while edge >= 0 { collect_anchors(gs::edges[edge].value, result); edge = gs::edges[edge].next; }
    return result;
}

fn parse_section(detail: i64, order: i64) {
    let title = child_summary(detail); var section = Section { title: title, slug: slug(title) };
    var nested: i64[>..] = []; details_children(detail, nested);
    if nested.len == 0 { groups.push(make_group(detail, title)); section.group_count++; }
    else { for child in nested { groups.push(make_group(child, child_summary(child))); section.group_count++; } }
    section.group_start = groups.len - section.group_count;
    if section.group_count == 0 || groups[section.group_start].lesson_count == 0 { gs::fail(gs::view(gs::cat(gs::store("Learn navigation group has no lessons: "), title))); }
    sections.push(section);
}

fn emit(path: const u8[:], input: const u8[:]) {
    var out: u8[>..] = []; out.append("{\"version\":1,\"source\":"); json::format_string(out, input); out.append(",\"sections\":[");
    for section, si in sections {
        if si > 0 { out.push(','); }
        out.append("{\"title\":"); json::format_string(out, gs::view(section.title)); out.append(",\"slug\":"); json::format_string(out, gs::view(section.slug)); format(out, ",\"order\":", si, ",\"groups\":[");
        for gi in section.group_count {
            let group = groups[section.group_start + gi];
            if gi > 0 { out.push(','); }
            out.append("{\"title\":"); json::format_string(out, gs::view(group.title)); out.append(",\"slug\":"); json::format_string(out, gs::view(group.slug)); format(out, ",\"order\":", gi, ",\"lessons\":[");
            for li in group.lesson_count {
                let lesson = lessons[group.lesson_start + li];
                if li > 0 { out.push(','); }
                out.append("{\"title\":"); json::format_string(out, gs::view(lesson.title)); out.append(",\"slug\":"); json::format_string(out, gs::view(lesson.slug)); out.append(",\"url\":"); json::format_string(out, gs::view(lesson.url)); format(out, ",\"order\":", li, ",\"sourceDoc\":"); if lesson.source.len > 0 { json::format_string(out, gs::view(lesson.source)); } else { out.append("null"); } out.push('}');
            }
            out.append("]}");
        }
        out.append("]}");
    }
    out.append("]}\n"); if !write_file_atomic(path, out) { gs::fail("cannot write Learn curriculum output"); }
}

fn emit_inspect(path: const u8[:], input: const u8[:]) {
    var out: u8[>..] = []; out.append("{\"version\":1,\"source\":"); json::format_string(out, input); out.append(",\"components\":[");
    for component, i in gs::components {
        if i > 0 { out.push(','); }
        out.append("{\"name\":"); json::format_string(out, gs::view(component.name)); format(out, ",\"propCount\":", component.props.count, ",\"originFile\":");
        if component.origin_file.len > 0 { json::format_string(out, gs::view(component.origin_file)); } else { out.append("null"); }
        out.push('}');
    }
    out.append("],\"moduleLoaded\":[");
    for module, i in gs::module_loaded { if i > 0 { out.push(','); } json::format_string(out, gs::view(module)); }
    out.append("],\"importedModules\":[");
    for module, i in gs::imported_modules {
        if i > 0 { out.push(','); }
        out.append("{\"alias\":"); json::format_string(out, gs::view(module.alias)); out.append(",\"path\":"); json::format_string(out, gs::view(module.path)); out.append(",\"nativeOnly\":"); out.append(if module.native_only { "true" } else { "false" }); out.push('}');
    }
    out.append("]}\n"); if !write_file_atomic(path, out) { gs::fail("cannot write Learn inspect output"); }
}

fn main() {
    let argv = args();
    if argv.len == 4 && argv[1] == "--inspect" {
        gs::module_load(gs::store(argv[2])); emit_inspect(argv[3], argv[2]); return;
    }
    if argv.len != 3 { gs::fail("usage: gslearn INPUT_COMPONENTS OUT_JSON | gslearn --inspect INPUT_GSX OUT_JSON"); }
    var raw: u8[>..] = []; if !read_file(argv[1], raw) { gs::fail("cannot read Learn sidebar source"); }
    gs::filename.clear(); gs::filename.append(argv[1]); gs::source.clear(); gs::source.append(raw); gs::validate_utf8(); gs::parse();
    let component = gs::component_index(gs::store("DocsSidebar")); if component < 0 { gs::fail("DocsSidebar component not found"); }
    let nav = find_nav(gs::components[component].tree); if nav < 0 { gs::fail("DocsSidebar Learn nav not found"); }
    var edge = gs::nodes[nav].list.head; var order: i64 = 0;
    while edge >= 0 { let child = gs::edges[edge].value; let n = gs::nodes[child]; if n.kind == gs::ELEMENT && gs::eq(n.text, "details") && !gs::eq(attr(child, "class"), "docs-nav-group docs-example-links") { parse_section(child, order); order++; } edge = gs::edges[edge].next; }
    if sections.len == 0 || seen_urls.len == 0 { gs::fail("Learn navigation hierarchy is empty; inspect DocsSidebar before exporting"); }
    emit(argv[2], argv[1]);
}
