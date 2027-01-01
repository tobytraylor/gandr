// File-route discovery and native dispatcher generation run in Goose.
namespace file_routes;
import std;
import os;
import json;
import common;
import sha256;

struct Route { path: gs::Text, file: gs::Text, module: gs::Text, title: gs::Text, has_title: bool = false, interactive: bool = false, layouts: gs::List = gs::List {}, stylesheets: gs::List = gs::List {}, dependencies: gs::List = gs::List {}, sources: gs::List = gs::List {} }
var pages: Route[>..] = [];
struct Directory { file: gs::Text, prefix: gs::Text, depth: i64, layouts: gs::List = gs::List {}, stylesheets: gs::List = gs::List {} }
var directories:      Directory[>..] = [];
var layout_files:     gs::Text[>..]  = [];
var stylesheet_files: gs::Text[>..]  = [];
var site_root = gs::Text {};
var project_root = gs::Text {};
struct Source { file: gs::Text, bytes: gs::Text, hash: gs::Text }
var sources: Source[>..] = [];
struct Validated { raw: gs::Text, hash: gs::Text, bytes: gs::Text }
var validated: Validated[>..] = [];
fn parent_directory(path: const u8[:]) -> gs::Text {
    var end = path.len; while end > 1 && path[end - 1] == '/' { end--; }
    var i = end; while i > 0 { i--; if path[i] == '/' { return gs::store(if i == 0 { "/" } else { path[..i] }); } }
    return gs::store(".");
}
fn scan_styles(directory: const u8[:], styles: gs::List&) {
    var bytes: u8[>..]       = []; if !list_dir(directory, bytes) { bad("cannot list stylesheet directory", directory); }
    var found: gs::Text[>..] = []; var i: i64 = 0;
    while i < bytes.len {
        let start = i; while i < bytes.len && bytes[i] != '\n' { i++; } let name = bytes[start..i]; i++;
        if name.len == 0 || name[0] == '.' || !ends_with(name, ".css") { continue; }
        var file: u8[>..] = []; format(file, directory, "/", name);
        if !is_dir(file) { found.push(gs::store(file)); }
    }
    sort(found) { a, b => compare(gs::view(a), gs::view(b)) < 0 };
    for file in found {
        var index: i64 = -1; for known, j in stylesheet_files { if gs::same(file, known) { index = j; break; } }
        if index < 0 { index = stylesheet_files.len; stylesheet_files.push(file); }
        var present = false; var p = styles.head; while p >= 0 { if gs::edges[p].value == index { present = true; break; } p = gs::edges[p].next; }
        if !present { gs::append(styles, index); }
    }
}
fn snapshot(file: gs::Text) -> i64 {
    for src, i in sources { if gs::same(src.file, file) { return i; } }
    var bytes: u8[>..] = []; if !read_file(gs::view(file), bytes) { bad("cannot snapshot source", gs::view(file)); }
    let stored = gs::store(bytes); let hash = gs::store(sha256::hex(gs::view(stored)));
    let i = sources.len; sources.push(Source { file: file, bytes: stored, hash: hash }); return i;
}
fn snapshot_dependency(display: gs::Text, raw: const u8[:]) -> i64 {
    for src, i in sources { if gs::same(src.file, display) { return i; } }
    for item in validated { if gs::eq(item.raw, raw) { let i = sources.len; sources.push(Source { file: display, bytes: item.bytes, hash: item.hash }); return i; } }
    var bytes: u8[>..] = []; if !read_file(raw, bytes) { bad("cannot snapshot source", raw); }
    let stored = gs::store(bytes); let hash = gs::store(sha256::hex(gs::view(stored)));
    let i = sources.len; sources.push(Source { file: display, bytes: stored, hash: hash }); return i;
}
fn authored_dependency(raw: const u8[:], normalized: u8[>..]&) -> bool {
    normalized.clear();
    if raw.len > 0 && raw[0] == '/' {
        let root = gs::view(project_root); var prefix: u8[>..] = []; prefix.append(root); prefix.push('/');
        if !starts_with(raw, prefix) { return false; }
        normalized.append(raw[prefix.len..]);
    } else { normalized.append(raw); }
    let path = normalized;
    if path.len == 0 || path[0] == '/' || find(path, "\\") >= 0 || find(path, "//") >= 0 || path == ".." || starts_with(path, "../") || ends_with(path, "/..") || find(path, "/../") >= 0 { return false; }
    return starts_with(path, "website/") || starts_with(path, "routes/") || starts_with(path, "examples/") || starts_with(path, "packages/") || starts_with(path, "extensions/") || starts_with(path, "docs/") || starts_with(path, "build/packages/");
}
fn route_base_source(route: i64, path: gs::Text) -> bool {
    if gs::same(pages[route].file, path) { return true; }
    var cursor = pages[route].layouts.head; while cursor >= 0 { if gs::same(layout_files[gs::edges[cursor].value], path) { return true; } cursor = gs::edges[cursor].next; }
    cursor = pages[route].stylesheets.head; while cursor >= 0 { if gs::same(stylesheet_files[gs::edges[cursor].value], path) { return true; } cursor = gs::edges[cursor].next; }
    return false;
}
fn manifest_dependencies(root: json::Node?, route: i64, strict: bool = true) {
    let dependencies = json::member(root, "dependencies"); if !dependencies { return; }
    match dependencies.val { Arr => {}, _ => { bad("invalid compiled route dependency list", "dependencies"); return; } }
    var seen: gs::Text[>..] = []; var item = dependencies.first;
    while item {
        let raw, ok = json::as_string(json::member(item, "path")); let expected, hash_ok = json::as_string(json::member(item, "sha256"));
        if !ok || !hash_ok || expected.len != 64 { bad("invalid compiled route dependency identity", "dependencies"); }
        var normalized: u8[>..] = [];
        if authored_dependency(raw, normalized) {
            // One actual content observation per distinct path, including
            // stale unrequested manifests. Compare each manifest's expected
            // hash against it; close with the existing fresh verification.
            var observed: i64 = -1;
            for entry, i in validated { if gs::eq(entry.raw, raw) { observed = i; break; } }
            if observed < 0 {
                var bytes: u8[>..] = [];
                if !read_file(raw, bytes) { if !strict { item .= item.next; continue; } bad("cannot read authored route dependency", raw); }
                observed = validated.len;
                validated.push(Validated { raw: gs::store(raw), hash: gs::store(sha256::hex(bytes)), bytes: gs::store(bytes) });
            }
            if !gs::eq(validated[observed].hash, expected) {
                if !strict { item .= item.next; continue; }
                bad("authored route dependency changed after compilation", raw);
            }
            let path = gs::store(normalized); for prior in seen { if gs::same(prior, path) { bad("duplicate authored route dependency", raw); } } seen.push(path);
            // A discovered page or layout may use the original absolute path
            // even when dependency names are displayed relative to the site.
            if route_base_source(route, path) || route_base_source(route, validated[observed].raw) {
                item .= item.next;
                continue;
            }
            let source = snapshot_dependency(path, raw); var duplicate = false; var prior = pages[route].dependencies.head;
            while prior >= 0 { if gs::edges[prior].value == source { duplicate = true; } prior = gs::edges[prior].next; }
            if !duplicate { gs::append(pages[route].dependencies, source); }
        }
        item .= item.next;
    }
}
fn copy_layouts(input: gs::List) -> gs::List { var out = gs::List {}; var p = input.head; while p >= 0 { gs::append(out, gs::edges[p].value); p = gs::edges[p].next; } return out; }
fn bad(message: const u8[:], path: const u8[:]) { gs::fail(gs::view(gs::cat(gs::store(message), gs::store(": "), gs::store(path)))); }
fn valid_segment(name: const u8[:]) -> bool {
    if name.len == 0 || name == "." || name == ".." { return false; }
    for c in name {
        if !gs::name_char(c) && c != '-' && c != '.' { return false; }
    }
    return true;
}
fn scan_dir(directory: const u8[:], prefix: const u8[:], depth: i64, layouts: gs::List, stylesheets: gs::List) {
    if depth > 32 { bad("route directory nesting exceeds 32", directory); }
    var entries: u8[>..] = [];
    if !list_dir(directory, entries) { bad("cannot list route directory", directory); }
    var i: i64 = 0;
    while i < entries.len {
        let start = i; while i < entries.len && entries[i] != '\n' { i++; }
        let name = entries[start..i]; i++;
        if name.len == 0 || name[0] == '.' { continue; }
        var file: u8[>..] = []; format(file, directory, "/", name);
        if is_dir(file) {
            var chain = copy_layouts(layouts); var candidate: u8[>..] = []; format(candidate, file, ".gsx");
            var styles = copy_layouts(stylesheets); scan_styles(file, styles);
            var template: u8[>..] = []; if read_file(candidate, template) { let id = layout_files.len; layout_files.push(gs::store(candidate)); gs::append(chain, id); }
            if name[0] == '(' && name[name.len - 1] == ')' {
                if name.len < 3 || !valid_segment(name[1..name.len - 1]) { bad("invalid route group", file); }
                directories.push(Directory { file: gs::store(file), prefix: gs::store(prefix), depth: depth + 1, layouts: chain, stylesheets: styles });
            } else {
                if !valid_segment(name) || name[0] == '_' { bad("unsupported route directory (dynamic segments/layouts are not implemented)", file); }
                var next: u8[>..] = []; format(next, prefix, "/", name);
                directories.push(Directory { file: gs::store(file), prefix: gs::store(next), depth: depth + 1, layouts: chain, stylesheets: styles });
            }
            continue;
        }
        if ends_with(name, ".meta.json") { bad("route .meta.json sidecars are no longer supported; use Title/Meta in the GSX page", file); }
        let markdown = ends_with(name, ".md");
        if !ends_with(name, ".gsx") && !markdown { continue; }
        let extension = if markdown { 3 } else { 4 };
        let stem = name[..name.len - extension];
        if !markdown { var sibling: u8[>..] = []; format(sibling, directory, "/", stem); if is_dir(sibling) { continue; } }
        if markdown && layouts.count == 0 { bad("Markdown route requires a matching GSX layout", file); }
        let named_index = stem.len >= 3 && stem[0] == '(' && stem[stem.len - 1] == ')';
        let label = if named_index { stem[1..stem.len - 1] } else { stem };
        if !valid_segment(label) || label[0] == '_' { bad("unsupported route filename (dynamic segments/layouts are not implemented)", file); }
        var path: u8[>..] = []; path.append(prefix);
        if stem != "index" && !named_index { format(path, "/", stem); }
        if path.len == 0 { path.push('/'); }
        for p in pages { if gs::view(p.path) == path { bad("duplicate URL from route files or groups", path); } }
        let digest = sha256::hex(path);
        let title = gs::cat(gs::store("Gandr / "), gs::store(if path == "/" { "Home" } else { path[1..] }));
        pages.push(Route { path: gs::store(path), file: gs::store(file), module: gs::cat(gs::store("page_"), gs::store(digest)), title: title, layouts: layouts, stylesheets: stylesheets });
        if pages.len > 1024 { bad("route count exceeds first-slice limit 1024", directory); }
    }
}
fn write_changed(path: const u8[:], bytes: const u8[:]) {
    var previous: u8[>..] = [];
    if read_file(path, previous) && previous == bytes { return; }
    if !write_file_atomic(path, bytes) { bad("cannot write generated route output", path); }
}
fn array_nonempty(root: json::Node?, name: const u8[:]) -> bool {
    let node = json::member(root, name);
    guard node else { bad("missing compiler manifest array", name); return false; }
    if node.first { return true; } return false;
}
fn demand_mode() -> bool {
    var mode: u8[>..] = []; var watch: u8[>..] = [];
    return env("GANDR_DEV_DEMAND", mode) && mode == "1" && env("GANDR_WATCH", watch) && watch == "1";
}
fn demanded(path: gs::Text) -> bool {
    if !demand_mode() { return true; } var target: u8[>..] = []; env("GANDR_DEMAND_ROUTE", target); return gs::eq(path, target);
}
fn validate(directory: const u8[:]) {
    // Validate every compiled page and collect the same provenance used by the
    // production dispatcher. This is deliberately separate from serialization
    // so development builds can publish a manifest without emitting routes.goose.
    for p, i in pages {
        var file: u8[>..] = []; format(file, directory, "/", gs::view(p.module), "/manifest.json");
        var text: u8[>..] = [];
        if !read_file(file, text) { if !demanded(p.path) { continue; } bad("missing compiled route manifest", file); }
        var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
        let root, err = json::parse(text, doc, decoded);
        if err.len > 0 { bad("invalid compiled route manifest", file); }
        pages[i].interactive = array_nonempty(root, "events") || array_nonempty(root, "effects");
        manifest_dependencies(root, i, demanded(p.path));
        let title, has_title = json::as_string(json::member(json::member(root, "head"), "title"));
        if has_title { pages[i].title = gs::store(title); pages[i].has_title = true; }
    }
    // Source closure is part of the manifest contract even when there is no
    // native dispatcher. Keep it in discovery order and retain the CSS set.
    for p, i in pages {
        var chain = gs::List {}; gs::append(chain, snapshot(p.file)); var cursor = p.layouts.head;
        while cursor >= 0 { gs::append(chain, snapshot(layout_files[gs::edges[cursor].value])); cursor = gs::edges[cursor].next; }
        cursor = p.stylesheets.head;
        while cursor >= 0 { gs::append(chain, snapshot(stylesheet_files[gs::edges[cursor].value])); cursor = gs::edges[cursor].next; }
        cursor = p.dependencies.head;
        while cursor >= 0 { gs::append(chain, gs::edges[cursor].value); cursor = gs::edges[cursor].next; }
        pages[i].sources = chain;
    }
    for file in stylesheet_files { snapshot(file); }
    // The cache avoids repeated reads across routes, but publication still
    // closes with one exact re-read per distinct imported file.
    for item in validated {
        var latest: u8[>..] = []; if !read_file(gs::view(item.raw), latest) || !gs::eq(item.hash, sha256::hex(latest)) { bad("authored route dependency changed during routing", gs::view(item.raw)); }
    }
}
fn emit_development(directory: const u8[:]) {
    let folder = str(directory, "/development"); if !make_dir(folder) || !make_dir(str(folder, "/snapshots")) || !make_dir(str(folder, "/sources")) { bad("cannot create development snapshots", folder); }
    var data: u8[>..] = []; format(data, "{\"format\":", if demand_mode() { 3 } else { 2 }, ",\"routes\":[");
    for p, i in pages {
        if i > 0 { data.push(','); } data.append("{\"path\":"); json::format_string(data, gs::view(p.path)); data.append(",\"title\":"); json::format_string(data, gs::view(p.title));
        format(data, ",\"interactive\":", p.interactive, ",\"native\":");
        var native: u8[>..] = []; if !read_file(str(directory, "/", gs::view(p.module), "/native-module.json"), native) { if demanded(p.path) { bad("missing native route module", gs::view(p.path)); } native.append("null"); } data.append(native);
        data.append(",\"sources\":["); var cursor = p.sources.head; var n: i64 = 0; while cursor >= 0 { if n > 0 { data.push(','); } format(data, gs::edges[cursor].value); n++; cursor = gs::edges[cursor].next; } data.append("]}");
    }
    data.append("],\"sources\":[");
    for source, i in sources { if i > 0 { data.push(','); } data.append("{\"file\":"); json::format_string(data, gs::view(source.file)); data.append(",\"sha256\":"); json::format_string(data, gs::view(source.hash)); data.push('}'); write_changed(str(folder, "/sources/", gs::view(source.hash)), gs::view(source.bytes)); }
    data.append("],\"stylesheets\":["); var site_css: i64 = -1;
    for file, i in stylesheet_files { if i > 0 { data.push(','); } let id = snapshot(file); format(data, id); if gs::same(file, gs::cat(site_root, gs::store("/site.css"))) { site_css = id; } }
    format(data, "],\"siteCss\":", site_css, "}\n"); let hash = sha256::hex(data); write_changed(str(folder, "/snapshots/", hash, ".json"), data); write_changed(str(folder, "/pending"), hash);
    var repo:       u8[>..] = []; if !env("GANDR_REPO_ROOT", repo) { bad("missing development framework root", ""); }
    var dispatcher: u8[>..] = []; if !read_file(str(repo, "/packages/server/development/routes.goose.in"), dispatcher) { bad("missing development dispatcher", ""); } write_changed(str(directory, "/routes.goose"), dispatcher);
}
fn emit(directory: const u8[:], public: const u8[:]) {
    var watch: u8[>..] = []; if env("GANDR_WATCH", watch) && watch == "1" { emit_development(directory); return; }
    var out:   u8[>..] = [];
    out.append("// Generated by packages/compiler/routes.goose. Do not edit.\nnamespace page_routes;\nimport std;\nimport os;\nimport routing;\nfn normalize(out:u8[>..]&,target:const u8[:]) -> bool { routing::path(out,target) }\n");
    for p in pages { format(out, "import ", gs::view(p.module), ";\n"); }
    for p, i in pages { if p.interactive { format(out, "var asset", i, ":u8[>..]=[];\n"); } }
    out.append("fn load_assets() {\n");
    for p, i in pages {
        if p.interactive {
            var file: u8[>..] = []; format(file, public, "/", gs::view(p.module), ".wasm");
            format(out, "    assert(read_file(", gs::view(gs::quoted(gs::store(file))), ",asset", i, "));\n");
        }
    }
    out.append("}\nfn shutdown() {}\nfn begin_request() {}\nfn development_revision() -> const u8[:] {\"\"}\nfn development_route_revision(target:const u8[:]) -> const u8[:] {\"\"}\nfn find(target:const u8[:]) -> i64 {\n    var path:u8[>..]=[]; if !routing::path(path,target) { return -1; }\n");
    for p, i in pages { format(out, "    if path==", gs::view(gs::quoted(p.path)), " { return ", i, "; }\n"); }
    out.append("    return -1;\n}\nfn title(id:i64) -> const u8[:] {\n");
    for p, i in pages { format(out, "    if id==", i, " { return ", gs::view(gs::quoted(p.title)), "; }\n"); }
    out.append("    return \"Gandr\";\n}\nfn head(id:i64,out:u8[>..]&) {\n");
    for p, i in pages {
        format(out, "    if id==", i, " { ", gs::view(p.module), "::head(out);");
        if !p.has_title {
            let fallback = gs::cat(gs::store("<title>"), gs::html_escape(p.title), gs::store("</title>"));
            format(out, " out.append(", gs::view(gs::quoted(fallback)), ");");
        }
        out.append(" return; }\n");
    }
    out.append("}\nfn wasm(id:i64) -> const u8[:] {\n");
    for p, i in pages { if p.interactive { format(out, "    if id==", i, " { return \"/_pages/", gs::view(p.module), ".wasm\"; }\n"); } }
    out.append("    return \"\";\n}\n");
    // Public static assets only. Enumerating this plan never renders a page or
    // starts its async work. The host may warm bytes without mounting owners.
    var preloads: u8[>..] = []; preloads.push('['); var first_preload = true;
    for p in pages {
        if !p.interactive { continue; }
        if !first_preload { preloads.push(','); } first_preload = false;
        preloads.append("{\"path\":"); json::format_string(preloads, gs::view(p.path));
        preloads.append(",\"assets\":["); var asset: u8[>..] = []; format(asset, "/_pages/", gs::view(p.module), ".wasm");
        json::format_string(preloads, asset); preloads.append("]}");
    }
    preloads.push(']');
    format(out, "fn preload_routes(out:u8[>..]&) { out.append(", gs::view(gs::quoted(gs::store(preloads))), "); }\n");
    out.append("fn html(id:i64,out:u8[>..]&,image:u8[>..]&) -> bool {\n");
    for p, i in pages {
        format(out, "    if id==", i, " { let prepared = ", gs::view(p.module), "::try_initial(); if !prepared.ok { return false; } let state:", gs::view(p.module), "::State[1]=[prepared.state]; ", gs::view(p.module), "::html(out,state[0]);");
        if p.interactive { out.append(" image.append(to_bytes(state));"); }
        out.append(" return true; }\n");
    }
    out.append("    return false;\n}\nfn asset_bytes(target:const u8[:],scratch:u8[>..]&) -> const u8[:] {\n    var path:u8[>..]=[]; if !routing::path(path,target) { return \"\"; }\n");
    for p, i in pages { if p.interactive { format(out, "    if path==\"/_pages/", gs::view(p.module), ".wasm\" { return asset", i, "; }\n"); } }
    out.append("    return \"\";\n}\nfn asset(target:const u8[:],out:u8[>..]&) -> bool {\n    var scratch:u8[>..]=[]; let bytes=asset_bytes(target,scratch); if bytes.len==0 {return false;} out.append(bytes); return true;\n}\n");
    out.append("fn source_name(id:i64) -> const u8[:] {\n");
    for source, i in sources { format(out, "    if id==", i, " { return ", gs::view(gs::quoted(source.file)), "; }\n"); }
    out.append("    return \"\";\n}\nfn source_data(id:i64) -> const u8[:] {\n");
    for source, i in sources { format(out, "    if id==", i, " { return ", gs::view(gs::quoted(source.bytes)), "; }\n"); }
    out.append("    return \"\";\n}\nfn source_count(id:i64) -> i64 {\n");
    for p, i in pages { format(out, "    if id==", i, " { return ", p.sources.count, "; }\n"); }
    out.append("    return 0;\n}\nfn source_index(id:i64,index:i64) -> i64 {\n");
    for p, i in pages {
        format(out, "    if id==", i, " {\n"); var cursor = p.sources.head; var n: i64 = 0;
        while cursor >= 0 { format(out, "        if index==", n, " { return ", gs::edges[cursor].value, "; }\n"); n++; cursor = gs::edges[cursor].next; }
        out.append("    }\n");
    }
    out.append("    return -1;\n}\nfn source_file(id:i64,index:i64) -> const u8[:] { source_name(source_index(id,index)) }\nfn source_bytes(id:i64,index:i64) -> const u8[:] { source_data(source_index(id,index)) }\n");
    format(out, "fn stylesheet_count() -> i64 { ", stylesheet_files.len, " }\nfn stylesheet_file(index:i64) -> const u8[:] {\n");
    for file, i in stylesheet_files { format(out, "    if index==", i, " { return ", gs::view(gs::quoted(file)), "; }\n"); }
    out.append("    return \"\";\n}\nfn stylesheet_bytes(file:const u8[:]) -> const u8[:] {\n");
    var site_css: i64 = -1; let css_file = gs::cat(site_root, gs::store("/site.css"));
    for file in stylesheet_files {
        let id = snapshot(file); format(out, "    if file==", gs::view(gs::quoted(file)), " { return source_data(", id, "); }\n");
        if gs::same(file, css_file) { site_css = id; }
    }
    out.append("    return \"\";\n}\n");
    format(out, "fn has_site_css() -> bool { ", site_css >= 0, " }\nfn site_css() -> const u8[:] { source_data(", site_css, ") }\n");
    var path: u8[>..] = []; format(path, directory, "/routes.goose"); write_changed(path, out);
}
fn manifest(directory: const u8[:], plan: bool = false) {
    var out: u8[>..] = []; out.append("{\"version\":1,\"routes\":[");
    for p, i in pages {
        if i > 0 { out.push(','); }
        out.append("{\"path\":"); json::format_string(out, gs::view(p.path));
        out.append(",\"file\":"); json::format_string(out, gs::view(p.file));
        out.append(",\"module\":"); json::format_string(out, gs::view(p.module));
        out.append(",\"title\":"); json::format_string(out, gs::view(p.title));
        format(out, ",\"interactive\":", p.interactive, ",\"layouts\":[");
        var cursor = p.layouts.head; var first = true; while cursor >= 0 { if !first { out.push(','); } first = false; json::format_string(out, gs::view(layout_files[gs::edges[cursor].value])); cursor = gs::edges[cursor].next; } out.append("],\"stylesheets\":[");
        cursor = p.stylesheets.head; first = true; while cursor >= 0 { if !first { out.push(','); } first = false; json::format_string(out, gs::view(stylesheet_files[gs::edges[cursor].value])); cursor = gs::edges[cursor].next; } out.append("]");
        if p.sources.count > 0 { out.append(",\"sources\":["); cursor = p.sources.head; first = true; while cursor >= 0 { if !first { out.push(','); } first = false; let source = sources[gs::edges[cursor].value]; out.append("{\"path\":"); json::format_string(out, gs::view(source.file)); out.append(",\"sha256\":"); json::format_string(out, gs::view(source.hash)); out.append("}"); cursor = gs::edges[cursor].next; } out.append("]"); }
        out.append("}");
    }
    out.append("]}\n"); var path: u8[>..] = []; format(path, directory, if plan { "/plan.json" } else { "/manifest.json" }); write_changed(path, out);
}
fn run() {
    let argv = args();
    if argv.len == 2 && (argv[1] == "--help" || argv[1] == "-h") { print("Usage: gsroutes ROUTES_DIR OUTPUT_DIR PUBLIC_DIR [--emit|--manifest-only]"); return; }
    if argv.len < 4 { gs::fail("Usage: gsroutes ROUTES_DIR OUTPUT_DIR PUBLIC_DIR [--emit|--manifest-only] [--mount ROOT PREFIX LAYOUT]"); }
    var emit_requested = false;
    var manifest_only = false;
    gs::filename.append(argv[1]);
    site_root = parent_directory(argv[1]); var supplied_root: u8[>..] = [];
    if env("GANDR_SOURCE_ROOT", supplied_root) {
        if supplied_root.len == 0 || supplied_root[0] != '/' || ends_with(supplied_root, "/") { gs::fail("GANDR_SOURCE_ROOT must be an absolute directory path"); }
        project_root = gs::store(supplied_root);
    } else if ends_with(gs::view(site_root), "/website") { project_root = parent_directory(gs::view(site_root)); } else { project_root = parent_directory(argv[2]); }
    var styles = gs::List {};
    var parent: u8[>..] = []; parent.append(gs::view(site_root)); scan_styles(parent, styles); scan_styles(argv[1], styles);
    directories.push(Directory { file: gs::store(argv[1]), prefix: gs::store(""), depth: 0, stylesheets: styles });
    var option: i64 = 4;
    while option < argv.len {
        if argv[option] == "--emit" { if emit_requested { gs::fail("duplicate --emit"); } emit_requested = true; option++; continue; }
        if argv[option] == "--manifest-only" { if manifest_only { gs::fail("duplicate --manifest-only"); } manifest_only = true; option++; continue; }
        if argv[option] != "--mount" || option + 3 >= argv.len { gs::fail("--mount requires ROOT PREFIX LAYOUT (or - for no layout)"); }
        let directory = argv[option + 1]; let prefix = argv[option + 2]; let layout = argv[option + 3];
        if !is_dir(directory) || prefix.len == 0 || prefix[0] != '/' || ends_with(prefix, "/") || find(prefix, "..") >= 0 || find(prefix, "//") >= 0 { gs::fail("invalid route mount root or URL prefix"); }
        var chain = gs::List {};
        if layout != "-" { if !file_exists(layout) { bad("missing mount layout", layout); } let id = layout_files.len; layout_files.push(gs::store(layout)); gs::append(chain, id); }
        directories.push(Directory { file: gs::store(directory), prefix: gs::store(prefix), depth: 0, layouts: chain, stylesheets: copy_layouts(styles) });
        option += 4;
    }
    var index: i64 = 0;
    while index < directories.len {
        let d = directories[index]; index++;
        // Owned copies survive text-arena growth during discovery.
        var file:   u8[>..] = []; file.append(gs::view(d.file));
        var prefix: u8[>..] = []; prefix.append(gs::view(d.prefix));
        scan_dir(file, prefix, d.depth, d.layouts, d.stylesheets);
    }
    if pages.len == 0 { gs::fail("no .gsx route files found"); }
    sort(pages) { a, b => compare(gs::view(a.path), gs::view(b.path)) < 0 };
    if !make_dir(argv[2]) { bad("cannot create route output directory", argv[2]); }
    if emit_requested && manifest_only { gs::fail("--emit and --manifest-only cannot be combined"); }
    if emit_requested || manifest_only { validate(argv[2]); }
    if emit_requested { emit(argv[2], argv[3]); }
    manifest(argv[2], !emit_requested && !manifest_only); print(pages.len, " file routes generated");
}
