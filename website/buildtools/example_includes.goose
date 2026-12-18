// Website-only include planning. Parse generated definitions once and walk the
// shared GSX AST; do not discover dependencies by inspecting rendered HTML.
import text from "../../packages/runtime/tasks/third_party/goose_text";
import std;
import os;
import json;
import common from "../../packages/compiler";
import common.parser;
import common.modules;
import common.documentation;
import common.sha256;
namespace g = gs;
struct Input { path: g::Text, hash: g::Text }
struct Module { path: g::Text, hash: g::Text, first: i64 = 0, count: i64 = 0 }
var inputs:   Input[>..]   = [];
var modules:  Module[>..]  = [];
var symbols:  g::Text[>..] = [];
var selected: bool[>..]    = [];
var visited:  bool[>..]    = [];
fn text(n: json::Node?, key: const u8[:]) -> g::Text {
    let value, ok = json::as_string(json::member(n, key)); if !ok { g::fail(str("include plan needs ", key)); } return g::store(value);
}
fn read(path: const u8[:]) -> u8[>..] {
    // The caller may lend a path from the shared text arena. Hash/source
    // registration can grow that arena, so retain an owned path first.
    var stable: u8[>..] = []; stable.append(path);
    var bytes:  u8[>..] = []; if !read_file(stable, bytes) { g::fail(str("missing include-planner input: ", stable)); }
    let hash = g::store(sha256::hex(bytes)); var seen = false;
    for old in inputs { if g::eq(old.path, stable) { if !g::same(old.hash, hash) { g::fail("include-planner input changed"); } seen = true; } }
    if !seen { inputs.push(Input { path: g::store(stable), hash: hash }); }
    return bytes;
}

fn load_source(path: const u8[:]) {
    let raw = read(path); g::filename.clear(); g::filename.append(path); g::source.clear(); g::position = 0;
    g::raw_source_hash = g::store(sha256::hex(raw));
    var i: i64 = 0; while i < raw.len { if raw[i] == 13 { g::source.push(10); i++; if i < raw.len && raw[i] == 10 { i++; } } else { g::source.push(raw[i]); i++; } }
    g::validate_utf8();
}
recursive fn reference(name: g::Text) {
    for module, i in modules { for j in module.count { if g::same(symbols[module.first + j], name) { selected[i] = true; } } }
    let component = g::component_index(name); if component < 0 || visited[component] { return; }
    visited[component] = true; walk(g::components[component].tree);
}
recursive fn walk(id: i64) {
    if id < 0 { return; } let n = g::nodes[id];
    if n.kind == g::ELEMENT || n.kind == g::NAME || n.kind == g::READ || n.kind == g::CALL { reference(n.text); }
    // Documentation players may delegate their literal source through this
    // explicit attribute; it is a component reference, not arbitrary text.
    if n.kind == g::ATTR && g::eq(n.text, "data-example-player") && n.a >= 0 && g::nodes[n.a].kind == g::STRING { reference(g::nodes[n.a].text); }
    var edge = n.attrs.head; while edge >= 0 { walk(g::edges[edge].value); edge = g::edges[edge].next; }
    edge = n.list.head; while edge >= 0 { walk(g::edges[edge].value); edge = g::edges[edge].next; }
    if n.kind == g::ATTR || n.kind == g::INTERPOLATION || n.kind == g::UNARY || n.kind == g::UNTRACK || n.kind == g::LATEST || n.kind == g::TYPED || n.kind == g::MEMBER || n.kind == g::ROW_BLOCK { walk(n.a); }
    if n.kind == g::BINARY || n.kind == g::INDEX { walk(n.a); walk(n.b); }
    if n.kind == g::CONDITIONAL { walk(n.a); walk(n.b); walk(n.c); }
}
struct State { components: i64, nodes: i64, edges: i64, decls: i64, records: i64, keys: i64, imports: i64, loaded: i64, hashes: i64, active: i64, signature: i64, im: i64, ie: i64, ien: i64, ies: i64, members: i64, functions: i64, ir: i64 }
fn state() -> State { return State { components: g::components.len, nodes: g::nodes.len, edges: g::edges.len, decls: g::declarations.len, records: g::records.len, keys: g::key_functions.len, imports: g::module_imports.len, loaded: g::module_loaded.len, hashes: g::module_hashes.len, active: g::module_active.len, signature: g::module_signature.len, im: g::imported_modules.len, ie: g::imported_enums.len, ien: g::imported_enum_names.len, ies: g::imported_enum_short_names.len, members: g::imported_members.len, functions: g::imported_functions.len, ir: g::imported_records.len }; }
fn restore(s: State) {
    g::components.resize(s.components); g::nodes.resize(s.nodes); g::edges.resize(s.edges); g::declarations.resize(s.decls); g::records.resize(s.records); g::key_functions.resize(s.keys); g::module_imports.resize(s.imports); g::module_loaded.resize(s.loaded); g::module_hashes.resize(s.hashes); g::module_active.resize(s.active); g::module_signature.resize(s.signature); g::imported_modules.resize(s.im); g::imported_enums.resize(s.ie); g::imported_enum_names.resize(s.ien); g::imported_enum_short_names.resize(s.ies); g::imported_members.resize(s.members); g::imported_functions.resize(s.functions); g::imported_records.resize(s.ir);
}
// Preserve imported source provenance before per-route parser state is restored.
fn capture_modules(first: i64) {
    for i in g::module_loaded.len - first {
        let index = first + i;
        let raw = read(g::view(g::module_loaded[index]));
        if !g::eq(g::module_hashes[index], sha256::hex(raw)) { g::fail("include-planner module changed during parsing"); }
    }
}
fn reset_visited() { visited.clear(); for i in g::components.len { visited.push(false); } }
fn scan_gsx(path: g::Text) {
    let before = state(); g::module_load(path); reset_visited();
    for i in g::components.len - before.components { walk(g::components[before.components + i].tree); }
    capture_modules(before.loaded); restore(before);
}
fn trim_line(s: const u8[:]) -> const u8[:] { var a: i64 = 0; var b = s.len; while a < b && (s[a] == 32 || s[a] == 9 || s[a] == 13) { a++; } while b > a && (s[b - 1] == 32 || s[b - 1] == 9 || s[b - 1] == 13) { b--; } return s[a..b]; }
fn scan_markdown(path: g::Text) {
    let raw = read(g::view(path)); var start: i64 = 0; var fence: i64 = 0; var marker: u8 = 0;
    reset_visited();
    while start < raw.len {
        var end = start; while end < raw.len && raw[end] != 10 { end++; } let line = trim_line(raw[start..end]); start = end + 1;
        let width = documentation::fence_width(line);
        if fence > 0 { if width >= fence && line[0] == marker && trim_line(line[width..]).len == 0 { fence = 0; } continue; }
        if width > 0 { fence = width; marker = line[0]; continue; }
        if starts_with(line, "<!-- gandr:example ") && ends_with(line, " -->") {
            var doc: json::Node[>..] = []; var strings: u8[>..] = []; let meta, error = json::parse(line[19..line.len - 4], doc, strings); if error.len > 0 { g::fail(error); }
            let ref, ok = json::as_string(json::member(meta, "ref"));
            if ok { reference(g::store(ref)); }
            else { let id = text(meta, "id"); var name: u8[>..] = []; name.append("DocBlock_"); for c in g::view(id) { name.push(if c == '-' { '_' } else { c }); } reference(g::store(name)); }
        }
        if starts_with(line, ":::example ") { reference(g::store(trim_line(line[11..]))); }
    }
}
struct Route { path: g::Text, file: g::Text, first: i64, count: i64 }
var route_files:    g::Text[>..] = [];
var shared_files:   g::Text[>..] = [];
var request_routes: Route[>..]   = [];
fn parse_request(raw: const u8[:]) {
    var rd: json::Node[>..] = []; var rs: u8[>..] = []; let plan, error = json::parse(raw, rd, rs); if error.len > 0 { g::fail(error); }
    let shared = json::member(plan, "shared"); guard shared else { g::fail("missing shared includes"); return; } var item = shared.first;
    while item { let value, ok = json::as_string(item); if !ok { g::fail("bad shared include"); } shared_files.push(g::store(value)); item .= item.next; }
    let routes = json::member(plan, "routes"); guard routes else { g::fail("missing routes"); return; } var route = routes.first;
    while route {
        var r = Route { path: text(route, "path"), file: text(route, "file"), first: route_files.len, count: 0 };
        for key in ["layouts", "includes"] { let entries = json::member(route, key); if entries { var entry = entries.first; while entry { let value, ok = json::as_string(entry); if !ok { g::fail("bad page include"); } route_files.push(g::store(value)); r.count++; entry .= entry.next; } } }
        request_routes.push(r); route .= route.next;
    }
}
fn main() {
    let argv = args(); if argv.len != 4 { g::fail("usage: example_includes MODULES.json REQUEST.json OUTPUT.json"); }
    let catalog = read(argv[1]); var doc: json::Node[>..] = []; var strings: u8[>..] = []; let root, error = json::parse(catalog, doc, strings); if error.len > 0 { g::fail(error); }
    let aggregate = text(root, "aggregate"); let aggregate_hash = text(root, "aggregateSha256"); let aggregate_raw = read(g::view(aggregate)); if !g::eq(aggregate_hash, sha256::hex(aggregate_raw)) { g::fail("example aggregate provenance mismatch"); }
    let list = json::member(root, "modules"); guard list else { g::fail("missing example module index"); return; } var item = list.first; var combined: u8[>..] = [];
    while item {
        var m = Module { path: text(item, "file"), hash: text(item, "sha256"), first: symbols.len }; let raw = read(g::view(m.path)); combined.append(raw); if !g::eq(m.hash, sha256::hex(raw)) { g::fail("example module provenance mismatch"); }
        let names = json::member(item, "symbols"); guard names else { g::fail("missing example module symbols"); return; } var symbol = names.first;
        while symbol { let value, ok = json::as_string(symbol); if !ok { g::fail("invalid example symbol"); } for previous in symbols { if g::eq(previous, value) { g::fail("duplicate example symbol"); } } symbols.push(g::store(value)); m.count++; symbol .= symbol.next; }
        modules.push(m); selected.push(false); item .= item.next;
    }
    if !g::eq(aggregate_hash, sha256::hex(combined)) { g::fail("example modules do not reconstruct aggregate"); }
    let request = read(argv[2]); parse_request(request);
    for file in shared_files { g::module_load(file); }
    g::module_load(aggregate); capture_modules(0);
    var out: u8[>..] = []; out.append("{\"version\":1,\"routes\":[");
    for route, ri in request_routes {
        for i in selected.len { selected[i] = false; }
        if ends_with(g::view(route.file), ".md") { scan_markdown(route.file); } else { scan_gsx(route.file); }
        for i in route.count { scan_gsx(route_files[route.first + i]); }
        if ri > 0 { out.push(','); } out.append("{\"path\":"); json::format_string(out, g::view(route.path)); out.append(",\"includes\":["); var first_module = true;
        for m, i in modules { if selected[i] { if !first_module { out.push(','); } first_module = false; json::format_string(out, g::view(m.path)); } }
        out.append("]}");
    }
    out.append("],\"inputs\":["); for input, i in inputs { if i > 0 { out.push(','); } out.append("{\"file\":"); json::format_string(out, g::view(input.path)); out.append(",\"sha256\":"); json::format_string(out, g::view(input.hash)); out.push('}'); } out.append("]}\n");
    if !write_file_atomic(argv[3], out) { g::fail("cannot write example include plan"); }
}
