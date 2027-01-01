// Build the compiler's offline guide cards from docs/guide.
// This is deliberately independent of gsxc: the guide is an input to the
// compiler toolchain and must not depend on the compiler's generated modules.
import std;
import os;
import json;
import text from "../packages/runtime/tasks/third_party/goose_text";
import common from "../packages/compiler";
import common.sha256;

struct Snippet {
    id:     gs::Text, file: gs::Text, mode: gs::Text,
    root:   gs::Text = gs::Text {}, component: gs::Text = gs::Text {},
    prefix: gs::Text = gs::Text {}, suffix: gs::Text = gs::Text {},
}
struct Topic {
    id:            gs::Text, title: gs::Text, summary: gs::Text, file: gs::Text,
    body:          gs::Text = gs::Text {}, max_bytes: i64 = 8192, bytes: i64 = 0, hash: gs::Text = gs::Text {},
    profiles_json: gs::Text = gs::Text {},
}
var root = gs::Text {};
var output = gs::Text {};
var snippets:          Snippet[>..]  = [];
var used_snippets:     Snippet[>..]  = [];
var topics:            Topic[>..]    = [];
var source_paths:      gs::Text[>..] = [];
var source_hashes:     gs::Text[>..] = [];
var dependency_paths:  gs::Text[>..] = [];
var dependency_hashes: gs::Text[>..] = [];
var catalog_hash = gs::Text {};
var examples_hash = gs::Text {};

fn fail(message: const u8[:]) { write_stderr(message); write_stderr("\n"); exit(2); }
fn path(dir: gs::Text, leaf: const u8[:]) -> gs::Text { var bytes: u8[>..] = []; bytes.append(gs::view(dir)); bytes.push('/'); bytes.append(leaf); return gs::store(bytes); }
fn safe_relative(value: const u8[:]) -> bool {
    for c in value { if c < 32 || c == 127 { return false; } }
    return value.len > 0 && value[0] != '/' && find(value, "\\") < 0 && find(value, "//") < 0 &&
        find(value, "..") < 0;
}
fn read(pathname: gs::Text) -> gs::Text {
    var bytes: u8[>..] = []; if !read_file(gs::view(pathname), bytes) { fail(str("cannot read ", gs::view(pathname))); }
    if starts(gs::view(pathname), gs::view(root)) {
        var known = false; for old in source_paths { if gs::same(old, pathname) { known = true; } }
        if !known { source_paths.push(pathname); source_hashes.push(gs::store(sha256::hex(bytes))); }
    }
    return gs::store(bytes);
}
fn keys(node: json::Node?, allowed: const u8[:]) {
    guard node else { fail("guide metadata must be an object"); return; }
    match node.val { Obj => {}, _ => { fail("guide metadata must be an object"); return; } }
    var seen: u8[>..] = []; var item = node.first;
    while item {
        let marker = str("|", item.key, "|");
        if find(allowed, marker) < 0 { fail(str("unknown guide field: ", item.key)); }
        if find(seen, marker) >= 0 { fail(str("duplicate guide field: ", item.key)); }
        seen.append(marker); item .= item.next;
    }
}
fn is_array(node: json::Node?) -> bool { guard node else { return false; } match node.val { Arr => { return true; }, _ => { return false; } } }
fn assert_fresh() {
    for item, i in source_paths { var bytes: u8[>..] = []; if !read_file(gs::view(item), bytes) || !gs::same(gs::store(sha256::hex(bytes)), source_hashes[i]) { fail(str("guide source changed during generation: ", gs::view(item))); } }
    for item, i in dependency_paths { var tree: u8[>..] = []; tree_fingerprint(item, tree); if !gs::same(gs::store(sha256::hex(tree)), dependency_hashes[i]) { fail(str("guide dependency changed during generation: ", gs::view(item))); } }
}
fn string(node: json::Node?, key: const u8[:], required: bool = true) -> gs::Text {
    let value = json::member(node, key); if !value { if required { fail(str("missing guide field: ", key)); } return gs::Text {}; }
    let text, ok = json::as_string(value); if !ok { fail(str("guide field must be a string: ", key)); }
    return gs::store(text);
}
fn integer(node: json::Node?, key: const u8[:], fallback: i64) -> i64 {
    let value = json::member(node, key); if !value { return fallback; }
    let number, ok = json::as_i64(value); if !ok { fail(str("guide field must be an integer: ", key)); } return number;
}
fn starts(value: const u8[:], prefix: const u8[:]) -> bool { return value.len >= prefix.len && value[..prefix.len] == prefix; }
fn guide_trim(value: const u8[:]) -> const u8[:] {
    var a: i64 = 0; var b = value.len;
    while a < b && (value[a] == ' ' || value[a] == '\t' || value[a] == '\r' || value[a] == '\n') { a++; }
    while b > a && (value[b - 1] == ' ' || value[b - 1] == '\t' || value[b - 1] == '\r' || value[b - 1] == '\n') { b--; }
    return value[a..b];
}
fn lines(value: const u8[:], out: gs::Text[>..]&) {
    var start: i64 = 0; for c, i in value { if c == '\n' { var end = i; if end > start && value[end - 1] == '\r' { end--; } out.push(gs::store(value[start..end])); start = i + 1; } }
    if start < value.len { out.push(gs::store(value[start..])); }
}
fn find_snippet(id: const u8[:]) -> Snippet {
    for item in snippets { if gs::view(item.id) == id { return item; } }
    fail(str("guide references unknown example: ", id)); return Snippet {};
}
fn source_block(item: Snippet) -> gs::Text {
    if !gs::eq(item.mode, "compile") { fail("embedded guide snippet examples must use compile mode"); }
    let source = read(path(root, gs::view(item.file)));
    var body: u8[>..] = []; body.append(gs::view(item.prefix)); body.append(gs::view(source)); body.append(gs::view(item.suffix));
    if !text::valid_utf8(body) { fail("guide example source is not valid UTF-8"); }
    var out: u8[>..] = []; out.append("```");
    if ends_with(gs::view(item.file), ".gsx") { out.append("gsx"); } else if ends_with(gs::view(item.file), ".goose") { out.append("goose"); }
    out.push('\n'); out.append(body); if out.len == 0 || out[out.len - 1] != '\n' { out.push('\n'); } out.append("```\n");
    return gs::store(out);
}
fn remember_snippet(item: Snippet) {
    for old in used_snippets { if gs::same(old.id, item.id) { return; } }
    used_snippets.push(item);
}
fn render(card: gs::Text) -> gs::Text {
    var owned: u8[>..] = []; owned.append(gs::view(card));
    if !text::valid_utf8(owned) { fail("guide card is not valid UTF-8"); }
    var rows: gs::Text[>..] = []; lines(owned, rows); var out: u8[>..] = [];
    for row in rows {
        let b = guide_trim(gs::view(row));
        if starts(b, "<!-- example: ") && b.len > 18 && b[b.len - 4..] == " -->" {
            let id = b[14..b.len - 4]; let item = find_snippet(id); remember_snippet(item); out.append(gs::view(source_block(item)));
        } else { out.append(gs::view(row)); out.push('\n'); }
    }
    return gs::store(out);
}
fn load_snippets(raw: gs::Text) {
    var owned: u8[>..] = []; owned.append(gs::view(raw)); examples_hash = gs::store(sha256::hex(owned));
    if !text::valid_utf8(owned) { fail("example registry is not valid UTF-8"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, err = json::parse(owned, nodes, scratch); if err.len > 0 { fail(err); }
    keys(doc, "|version|files|inline|snippets|"); let list = json::member(doc, "snippets"); if !list || !is_array(list) { fail("docs/examples.json snippets must be an array"); }
    var item = list.first; while item {
        let id = string(item, "id"); let file = string(item, "file"); let mode = string(item, "mode");
        let name = gs::view(file);
        if !safe_relative(name) { fail("example source path is unsafe"); }
        if gs::eq(mode, "skip") && (ends_with(name, ".tsx") || ends_with(name, ".rs")) { item .= item.next; continue; }
        if !ends_with(name, ".gsx") && !ends_with(name, ".goose") { fail("example source path is unsafe"); }
        for old in snippets { if gs::same(old.id, id) { fail("duplicate guide example id"); } }
        snippets.push(Snippet { id: id, file: file, mode: mode, root: string(item, "root", false), component: string(item, "component", false), prefix: string(item, "prefix", false), suffix: string(item, "suffix", false) });
        item .= item.next;
    }
}
fn load_topics(raw: gs::Text) {
    var owned: u8[>..] = []; owned.append(gs::view(raw)); catalog_hash = gs::store(sha256::hex(owned));
    if !text::valid_utf8(owned) { fail("guide catalog is not valid UTF-8"); }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, err = json::parse(owned, nodes, scratch); if err.len > 0 { fail(err); }
    keys(doc, "|format|topics|");
    let format_number, ok = json::as_i64(json::member(doc, "format")); if !ok || format_number != 1 { fail("guide catalog format must be 1"); }
    let list = json::member(doc, "topics"); if !list || !is_array(list) { fail("guide catalog topics must be an array"); }
    var item = list.first; while item {
        keys(item, "|id|title|summary|profiles|file|maxBytes|"); let id = string(item, "id"); if id.len == 0 || id.len > 64 || gs::view(id)[0] == '-' || gs::eq(id, "list") { fail("guide topic id is reserved or invalid"); }
        for c in gs::view(id) { if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-') { fail("guide topic id is unsafe"); } }
        let file = string(item, "file"); if !safe_relative(gs::view(file)) || !ends_with(gs::view(file), ".md") { fail("guide card path is unsafe"); }
        let max = integer(item, "maxBytes", 8192); if max <= 0 || max > 8192 { fail("guide card maxBytes must be 1..8192"); }
        var topic = Topic { id: id, title: string(item, "title"), summary: string(item, "summary"), file: file, max_bytes: max };
        if topic.title.len == 0 || topic.summary.len == 0 { fail("guide title and summary must be nonempty"); }
        let profiles = json::member(item, "profiles"); if !profiles || !is_array(profiles) { fail("guide topic profiles must be an array"); }
        var profile_json: u8[>..] = []; profile_json.push('['); var profile = profiles.first; var profile_count: i64 = 0; while profile { let value, good = json::as_string(profile); if !good || value.len == 0 { fail("guide profile must be a nonempty string"); } if profile_count > 0 { profile_json.push(','); } json::format_string(profile_json, value); profile_count++; profile .= profile.next; } profile_json.push(']'); topic.profiles_json = gs::store(profile_json);
        if profile_count == 0 { fail("guide topic requires a supported profile scope"); }
        if topics.len >= 32 { fail("guide catalog exceeds 32 topics"); }
        topic.body = render(read(path(root, gs::view(file)))); topic.bytes = gs::view(topic.body).len; if topic.bytes > topic.max_bytes { fail(str("guide card exceeds maxBytes: ", gs::view(id))); }
        for prior in topics { if gs::same(prior.id, topic.id) { fail(str("duplicate guide topic: ", gs::view(id))); } }
        topic.hash = gs::store(sha256::hex(gs::view(topic.body))); topics.push(topic); item .= item.next;
    }
    if topics.len == 0 { fail("guide catalog must contain a topic"); }
    var has_start = false; for topic in topics { if gs::eq(topic.id, "start") { has_start = true; } } if !has_start { fail("guide catalog requires a start topic"); }
}
fn metadata(out: u8[>..]&, topic: Topic, include_source: bool) {
    out.append("{\"id\":"); json::format_string(out, gs::view(topic.id)); out.append(",\"title\":"); json::format_string(out, gs::view(topic.title)); out.append(",\"summary\":"); json::format_string(out, gs::view(topic.summary)); out.append(",\"profiles\":"); out.append(gs::view(topic.profiles_json)); out.append(",\"bytes\":"); format(out, topic.bytes); out.append(",\"sha256\":"); json::format_string(out, gs::view(topic.hash));
    if include_source { out.append(",\"file\":"); json::format_string(out, gs::view(topic.file)); out.append(",\"maxBytes\":"); format(out, topic.max_bytes); } out.push('}');
}
fn changed(pathname: gs::Text, bytes: const u8[:]) { var old: u8[>..] = []; if read_file(gs::view(pathname), old) && old == bytes { return; } if !write_file_atomic(gs::view(pathname), bytes) { fail(str("cannot write ", gs::view(pathname))); } }
fn retire_cards(cards: gs::Text) {
    var old:   u8[>..]         = []; if !read_file(gs::view(path(output, "manifest.json")), old) { return; }
    var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, err = json::parse(old, nodes, scratch);
    if err.len > 0 { fail("previous generated guide manifest is invalid"); }
    let list = json::member(doc, "topics"); if !list || !is_array(list) { fail("previous generated guide topics are invalid"); }
    var item = list.first;
    while item {
        let id, ok = json::as_string(json::member(item, "id"));
        if !ok || id.len == 0 || id.len > 64 { fail("previous generated guide id is invalid"); }
        for c in id { if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-') { fail("previous generated guide id is unsafe"); } }
        var keep = false; for topic in topics { if gs::view(topic.id) == id { keep = true; } }
        if !keep { var leaf: u8[>..] = []; leaf.append(id); leaf.append(".md"); let stale = path(cards, leaf); if file_exists(gs::view(stale)) && !delete_file(gs::view(stale)) { fail("cannot retire generated guide card"); } }
        item .= item.next;
    }
}
fn relative(pathname: gs::Text) -> gs::Text { let b = gs::view(pathname); return gs::store(b[root.len + 1..]); }
fn digest_file(pathname: gs::Text) -> gs::Text { var bytes: u8[>..] = []; if !read_file(gs::view(pathname), bytes) { fail(str("cannot read fingerprint input: ", gs::view(pathname))); } return gs::store(sha256::hex(bytes)); }
struct TreeEntry { path: gs::Text, name: gs::Text = gs::Text {}, depth: i64 = 0, close: bool = false }
fn tree_fingerprint(pathname: gs::Text, out: u8[>..]&) {
    var stack: TreeEntry[>..] = []; stack.push(TreeEntry { path: pathname });
    while stack.len > 0 {
        let item = stack[stack.len - 1]; stack.resize(stack.len - 1);
        if item.depth > 64 { fail("fingerprint directory nesting exceeds 64 levels"); }
        if item.close { out.append("}\n"); continue; }
        if !is_dir(gs::view(item.path)) { out.append(gs::view(relative(item.path))); out.push(':'); out.append(gs::view(digest_file(item.path))); out.push('\n'); continue; }
        out.append("directory:"); out.append(gs::view(relative(item.path))); out.append("{\n");
        var raw:   u8[>..]       = []; if !list_dir(gs::view(item.path), raw) { fail(str("cannot enumerate fingerprint input: ", gs::view(item.path))); }
        var names: gs::Text[>..] = []; var at: i64 = 0; while at < raw.len { let start = at; while at < raw.len && raw[at] != '\n' { at++; } if at > start && raw[start] != '.' { names.push(gs::store(raw[start..at])); } at++; }
        sort(names) { a, b => compare(gs::view(a), gs::view(b)) < 0 };
        stack.push(TreeEntry { path: item.path, close: true });
        var i = names.len; while i > 0 { i--; let child = gs::cat(item.path, gs::cat(gs::store("/"), names[i])); stack.push(TreeEntry { path: child, name: names[i], depth: item.depth + 1 }); }
    }
}
fn emit_module(build_id: gs::Text, set_hash: gs::Text, index: gs::Text, text: gs::Text) {
    var out: u8[>..] = []; out.append("// Generated by tools/guides.goose. Do not edit.\nnamespace guide_data;\n");
    out.append("fn compiler_build_id() -> const u8[:] { return "); json::format_string(out, gs::view(build_id)); out.append("; }\nfn guide_set_hash() -> const u8[:] { return "); json::format_string(out, gs::view(set_hash)); out.append("; }\n");
    format(out, "fn count() -> i64 { return ", topics.len, "; }\n");
    out.append("fn id(index:i64) -> const u8[:] { "); for topic, i in topics { format(out, "if index==", i, " { return "); json::format_string(out, gs::view(topic.id)); out.append("; }"); } out.append(" return \"\"; }\n");
    out.append("fn topic_json(index:i64) -> const u8[:] { "); for topic, i in topics { format(out, "if index==", i, " { return "); var meta: u8[>..] = []; metadata(meta, topic, false); json::format_string(out, meta); out.append("; }"); } out.append(" return \"\"; }\n");
    out.append("fn body(index:i64) -> const u8[:] { "); for topic, i in topics { format(out, "if index==", i, " { return "); json::format_string(out, gs::view(topic.body)); out.append("; }"); } out.append(" return \"\"; }\n");
    out.append("fn index_json() -> const u8[:] { return "); json::format_string(out, gs::view(index)); out.append("; }\nfn index_text() -> const u8[:] { return "); json::format_string(out, gs::view(text)); out.append("; }\n");
    changed(path(output, "guide_data.goose"), out);
}
fn main() {
    let argv = args(); if argv.len != 3 { fail("usage: gsguide ROOT OUT"); }
    root = gs::store(argv[1]); output = gs::store(argv[2]); if root.len == 0 || gs::view(root)[0] != '/' || find(gs::view(root), "..") >= 0 { fail("ROOT must be a safe absolute path"); }
    if !is_dir(gs::view(root)) { fail("ROOT is not a directory"); } if !is_dir(gs::view(output)) && !make_dir(gs::view(output)) { fail("cannot create guide output"); }
    load_snippets(read(path(root, "docs/examples.json"))); load_topics(read(path(root, "docs/guide/catalog.json")));
    var set_input: u8[>..] = []; set_input.append("catalog:"); set_input.append(gs::view(catalog_hash)); set_input.append("\nexamples:"); set_input.append(gs::view(examples_hash));
    for topic in topics { set_input.append("\nid:"); set_input.append(gs::view(topic.id)); set_input.append("\ntitle:"); set_input.append(gs::view(topic.title)); set_input.append("\nsummary:"); set_input.append(gs::view(topic.summary)); set_input.append("\nfile:"); set_input.append(gs::view(topic.file)); set_input.append("\nprofiles:"); set_input.append(gs::view(topic.profiles_json)); set_input.append("\nmax:"); format(set_input, topic.max_bytes); set_input.append("\nbody:"); set_input.append(gs::view(topic.hash)); }
    for item in used_snippets { set_input.append("\nexample:"); set_input.append(gs::view(item.id)); set_input.append("\nfile:"); set_input.append(gs::view(item.file)); set_input.append("\nprefix:"); set_input.append(gs::view(item.prefix)); set_input.append("\nsuffix:"); set_input.append(gs::view(item.suffix)); let source = read(path(root, gs::view(item.file))); set_input.append("\nsource:"); set_input.append(sha256::hex(gs::view(source))); }
    let set_hash = gs::store(sha256::hex(set_input));
    var build_input: u8[>..] = []; build_input.append("guide-v1\0"); build_input.append(gs::view(set_hash));
    for file in ["packages/compiler", "packages/formatting", "packages/highlight", "packages/runtime/tasks/third_party/goose_text", "scripts/goose", "scripts/gsxc", "scripts/compiler_bootstrap.py", "scripts/gsguide", "tools/guides.goose", ".tools/goose-v2026.6-linux-x64/goose", ".tools/goose-v2026.6-linux-x64/stdlib"] { let name = path(root, file); var tree: u8[>..] = []; tree_fingerprint(name, tree); let hash = gs::store(sha256::hex(tree)); dependency_paths.push(name); dependency_hashes.push(hash); build_input.append(file); build_input.push('\0'); build_input.append(gs::view(hash)); build_input.push('\0'); }
    let build_id = gs::store(sha256::hex(build_input));
    var index:       u8[>..] = []; index.append("{\"schemaVersion\":1,\"compilerBuildId\":"); json::format_string(index, gs::view(build_id)); index.append(",\"guideSetHash\":"); json::format_string(index, gs::view(set_hash)); index.append(",\"kind\":\"index\",\"topics\":["); for topic, i in topics { if i > 0 { index.push(','); } metadata(index, topic, false); } index.append("]}");
    var total_bytes: i64     = 0; for topic in topics { total_bytes += topic.bytes; } if total_bytes > 65536 || index.len > 6144 { fail("guide set exceeds its size budget"); }
    var index_lines: i64     = 1; for c in index { if c == '\n' { index_lines++; } } if index_lines > 48 { fail("guide index exceeds its line budget"); }
    var text:        u8[>..] = []; for topic in topics { text.append(gs::view(topic.id)); text.push('\t'); text.append(gs::view(topic.title)); text.push('\t'); text.append(gs::view(topic.summary)); text.push('\n'); }
    if text.len > 6144 { fail("guide plaintext index exceeds its byte budget"); } var text_lines: i64 = 0; for c in text { if c == '\n' { text_lines++; } } if text_lines > 48 { fail("guide plaintext index exceeds its line budget"); }
    assert_fresh();
    let cards = gs::cat(output, gs::store("/cards")); if !is_dir(gs::view(cards)) && !make_dir(gs::view(cards)) { fail("cannot create guide cards"); }
    retire_cards(cards);
    for topic in topics { changed(gs::cat(cards, gs::cat(gs::store("/"), gs::cat(topic.id, gs::store(".md")))), gs::view(topic.body)); }
    var manifest: u8[>..] = []; manifest.append("{\"format\":1,\"compilerBuildId\":"); json::format_string(manifest, gs::view(build_id)); manifest.append(",\"guideSetHash\":"); json::format_string(manifest, gs::view(set_hash)); manifest.append(",\"sourceFiles\":["); for item, i in source_paths { if i > 0 { manifest.push(','); } manifest.append("{\"path\":"); json::format_string(manifest, gs::view(relative(item))); manifest.append(",\"sha256\":"); json::format_string(manifest, gs::view(source_hashes[i])); manifest.append("}"); } manifest.append("],\"dependencies\":["); for item, i in dependency_paths { if i > 0 { manifest.push(','); } manifest.append("{\"path\":"); json::format_string(manifest, gs::view(relative(item))); manifest.append(",\"sha256\":"); json::format_string(manifest, gs::view(dependency_hashes[i])); manifest.append("}"); } manifest.append("],\"topics\":["); for topic, i in topics { if i > 0 { manifest.push(','); } metadata(manifest, topic, true); } manifest.append("]}\n"); changed(path(output, "manifest.json"), manifest);
    var registry: u8[>..] = []; registry.append("{\"version\":1,\"inline\":[],\"files\":["); var first_file = true; for topic in topics { if starts(gs::view(topic.file), "docs/diagnostics/") { if !first_file { registry.push(','); } first_file = false; json::format_string(registry, gs::view(topic.file)); } } registry.append("],\"snippets\":["); for item, i in used_snippets { if i > 0 { registry.push(','); } registry.append("{\"id\":"); json::format_string(registry, gs::view(item.id)); registry.append(",\"file\":"); json::format_string(registry, gs::view(item.file)); registry.append(",\"mode\":"); json::format_string(registry, gs::view(item.mode)); if item.root.len > 0 { registry.append(",\"root\":"); json::format_string(registry, gs::view(item.root)); } if item.component.len > 0 { registry.append(",\"component\":"); json::format_string(registry, gs::view(item.component)); } if item.prefix.len > 0 { registry.append(",\"prefix\":"); json::format_string(registry, gs::view(item.prefix)); } if item.suffix.len > 0 { registry.append(",\"suffix\":"); json::format_string(registry, gs::view(item.suffix)); } registry.append("}"); } registry.append("]}\n"); changed(path(output, "examples.json"), registry);
    emit_module(build_id, set_hash, gs::store(index), gs::store(text)); print(topics.len, " guide cards");
}
