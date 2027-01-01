import text from "../packages/runtime/tasks/third_party/goose_text";
// Documentation extraction and verdicts live in Goose. The Python driver only
// invokes the pinned toolchains and captures bounded process observations.
import std;
import os;
import json;
import common from "../packages/compiler";
import common.sha256;
import common.parser;
import common.modules;
import common.documentation;
import formatter from "../packages/formatting";
namespace g = gs;
namespace fm = gsx_format;

struct Case {
    id:   g::Text, mode: g::Text, language: g::Text = g::Text {}, file: g::Text = g::Text {},
    hash: g::Text                                   = g::Text {}, body: g::Text = g::Text {}, prefix: g::Text = g::Text {}, suffix: g::Text = g::Text {},
    root: g::Text                                   = g::Text {}, component: g::Text = g::Text {}, expected: g::Text = g::Text {}, diagnostic: g::Text = g::Text {}, reason: g::Text = g::Text {},
    line: i64                                       = 1, has_expected: bool = false, used: bool = false, include: bool = false,
    // Registry-backed snippets are complete source files. Keep their exact
    // snapshot for display, but compile the canonical file so relative imports
    // resolve from the source tree rather than from build/doc-examples.
    whole_file: bool = false, preview: bool = false, inline_block: bool = false,
}
struct Line { text: g::Text, number: i64 }
const WASM_HEADER: u8[8] = [0, 97, 115, 109, 1, 0, 0, 0];
var cases:        Case[>..] = [];
var inline_cases: Case[>..] = [];
var current_file = g::Text {};
var current_hash = g::Text {};
var current_line: i64 = 1;

fn bad(message: const u8[:]) {
    var out: u8[>..] = []; format(out, g::view(current_file), ":", current_line, ": ", message, "\n");
    write_stderr(out); exit(2);
}
fn digest(bytes: const u8[:]) -> g::Text { return g::store(sha256::hex(bytes)); }
fn clean_space(bytes: const u8[:]) -> g::Text {
    var a: i64 = 0; var b = bytes.len;
    while a < b && (bytes[a] == ' ' || bytes[a] == '\t' || bytes[a] == '\r' || bytes[a] == '\n') { a++; }
    while b > a && (bytes[b - 1] == ' ' || bytes[b - 1] == '\t' || bytes[b - 1] == '\r' || bytes[b - 1] == '\n') { b--; }
    return g::store(bytes[a..b]);
}
fn string(n: json::Node?, key: const u8[:], required: bool = false) -> g::Text {
    let value = json::member(n, key);
    if !value { if required { bad(str("missing string field: ", key)); } return g::Text {}; }
    let text, ok = json::as_string(value); if !ok { bad(str("expected string field: ", key)); }
    return g::store(text);
}
fn integer(n: json::Node?, key: const u8[:]) -> i64 {
    let value, ok = json::as_i64(json::member(n, key)); if !ok { bad(str("expected integer field: ", key)); } return value;
}
fn keys(n: json::Node?, allowed: const u8[:]) {
    guard n else { bad("expected metadata object"); return; }
    match n.val { Obj => {}, _ => { bad("expected metadata object"); return; } }
    var c = n.first; var seen: g::Text[>..] = [];
    while c {
        let key = g::store(c.key);
        for old in seen { if g::same(old, key) { bad("duplicate metadata field"); } } seen.push(key);
        if find(allowed, str("|", c.key, "|")) < 0 { bad(str("unknown metadata field: ", c.key)); }
        c .= c.next;
    }
}
fn array(n: json::Node?) {
    guard n else { bad("expected array"); return; }
    match n.val { Arr => {}, _ => { bad("expected array"); } }
}
fn metadata(n: json::Node?) -> Case {
    keys(n, "|id|mode|file|prefix|suffix|root|stdout|diagnostic|reason|component|include|preview|");
    var c = Case { id: string(n, "id", true), mode: string(n, "mode", true), file: string(n, "file"),
           prefix:    string(n, "prefix"), suffix: string(n, "suffix"), root: string(n, "root"),
           component: string(n, "component"), expected: string(n, "stdout"), diagnostic: string(n, "diagnostic"), reason: string(n, "reason"),
           has_expected: json::member(n, "stdout") != null };
    let preview = json::member(n, "preview"); if preview { let value, ok = json::as_bool(preview); if !ok { bad("preview must be boolean"); } c.preview = value; }
    let included = json::member(n, "include"); if included { let value, ok = json::as_bool(included); if !ok { bad("include must be boolean"); } c.include = value; }
    if c.id.len == 0 || c.id.len > 80 { bad("example id must have 1..80 lowercase letters, digits, hyphens or underscores"); }
    for b in g::view(c.id) { if !(b >= 'a' && b <= 'z') && !(b >= '0' && b <= '9') && b != '-' && b != '_' { bad("invalid example id"); } }
    if !g::eq(c.mode, "compile") && !g::eq(c.mode, "run") && !g::eq(c.mode, "reject") && !g::eq(c.mode, "skip") { bad("mode must be compile, run, reject or skip"); }
    if g::eq(c.mode, "skip") && clean_space(g::view(c.reason)).len == 0 { bad("skipped examples need a reason"); }
    if g::eq(c.mode, "reject") && clean_space(g::view(c.diagnostic)).len == 0 { bad("rejected examples need an expected diagnostic substring"); }
    if c.has_expected && !g::eq(c.mode, "run") { bad("stdout assertions require run mode"); }
    if c.diagnostic.len > 0 && !g::eq(c.mode, "reject") { bad("diagnostic assertions require reject mode"); }
    if c.reason.len > 0 && !g::eq(c.mode, "skip") { bad("reason requires skip mode"); }
    return c;
}
fn add(c: Case) {
    if cases.len >= 512 { bad("documentation example limit is 512"); }
    if c.body.len > 65536 || c.prefix.len + c.suffix.len > 65536 { bad("example source/context exceeds 64 KiB"); }
    if c.language.len == 0 || c.file.len == 0 { bad("example needs a language and original source"); }
    if c.preview && (!g::eq(c.language, "gsx") || g::eq(c.mode, "skip") || g::eq(c.mode, "reject") || c.prefix.len > 0 || c.suffix.len > 0) { bad("inline previews require a complete compile/run GSX example without hidden setup"); }
    if c.include && (!g::eq(c.language, "gsx") || g::eq(c.mode, "skip") || g::eq(c.mode, "reject") || c.prefix.len > 0 || c.suffix.len > 0) { bad("included live snippets require complete verified GSX without setup"); }
    for old in cases { if g::same(old.id, c.id) { bad(str("duplicate example id: ", g::view(c.id))); } }
    if c.root.len == 0 { var value = c; value.root = g::store("App"); cases.push(value); } else { cases.push(c); }
}
fn lines(text: g::Text, first: i64) -> Line[>..] {
    var out: Line[>..] = []; let bytes = g::view(text); var start: i64 = 0; var number = first;
    for c, i in bytes { if c == '\n' { var end = i; if end > start && bytes[end - 1] == '\r' { end--; } out.push(Line { text: g::store(bytes[start..end]), number: number }); number++; start = i + 1; } }
    if start < bytes.len { out.push(Line { text: g::store(bytes[start..]), number: number }); } return out;
}
fn fence(text: g::Text) -> i64 {
    let b = g::view(text); if b.len < 3 || (b[0] != '`' && b[0] != '~') { return 0; }
    var n: i64 = 0; while n < b.len && b[n] == b[0] { n++; } return if n >= 3 { n } else { 0 };
}
fn markdown(text: g::Text, first: i64 = 1) {
    let rows = lines(text, first); var i: i64 = 0; var last: i64 = -1;
    var pending = g::Text {};
    while i < rows.len {
        current_line = rows[i].number; let header = clean_space(g::view(rows[i].text)); let width = fence(header);
        if starts_with(g::view(header), "<!-- gandr:example ") && ends_with(g::view(header), " -->") {
            let raw = g::view(header); let annotation = g::store(raw[19..raw.len - 4]); var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
            let meta, error = json::parse(g::view(annotation), doc, decoded); if error.len > 0 { bad(error); }
            if json::member(meta, "ref") {
                i++; var closed = false;
                while i < rows.len {
                    let value = clean_space(g::view(rows[i].text));
                    if g::eq(value, "<!-- /gandr:example -->") { closed = true; i++; break; }
                    let n = fence(value); i++;
                    if n > 0 { let marker = g::view(value)[0]; while i < rows.len { let end = clean_space(g::view(rows[i].text)); i++; let w = fence(end); if w >= n && g::view(end)[0] == marker && clean_space(g::view(end)[w..]).len == 0 { break; } } }
                }
                if !closed { bad("unclosed source-linked documentation example"); } last = -1; continue;
            }
            if pending.len > 0 { bad("documentation annotation needs a code fence"); } pending = annotation; i++; continue;
        }
        if width == 0 { if header.len > 0 { last = -1; } i++; continue; }
        let info = clean_space(g::view(header)[width..]); let bytes = g::view(info); var end: i64 = 0;
        while end < bytes.len && bytes[end] != ' ' && bytes[end] != '\t' { end++; }
        let language = g::store(bytes[..end]); var annotation = clean_space(bytes[end..]); let from_comment = pending.len > 0;
        if from_comment { if annotation.len > 0 { bad("use one metadata annotation per fence"); } annotation = pending; pending = g::Text {}; }
        let start = rows[i].number + 1; let marker = g::view(header)[0]; i++; var body: u8[>..] = []; var closed = false;
        while i < rows.len {
            let line = clean_space(g::view(rows[i].text)); let count = fence(line);
            if count >= width && g::view(line)[0] == marker && clean_space(g::view(line)[count..]).len == 0 { closed = true; i++; break; }
            body.append(g::view(rows[i].text)); body.push('\n'); i++;
        }
        if !closed { bad("unclosed documentation fence"); }
        if g::eq(language, "output") {
            if last < 0 || annotation.len > 0 { bad("output fence must follow a run example"); }
            if !g::eq(cases[last].mode, "run") || cases[last].has_expected { bad("duplicate or non-run output assertion"); }
            cases[last].expected = g::store(body); cases[last].has_expected = true; last = -1; continue;
        }
        if !g::eq(language, "goose") && !g::eq(language, "gsx") { last = -1; continue; }
        current_line = start;
        if annotation.len == 0 { bad("unclassified code fence: add explicit id and verification mode"); }
        var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
        let node, error = json::parse(g::view(annotation), doc, decoded); if error.len > 0 { bad(error); }
        var c = metadata(node); c.inline_block = from_comment;
        if from_comment && c.component.len == 0 { var name: u8[>..] = []; name.append("DocBlock_"); for b in g::view(c.id) { name.push(if b == '-' { '_' } else { b }); } c.component = g::store(name); }
        if c.file.len > 0 { bad("fenced examples cannot override their source file"); }
        c.language = language; c.file = current_file; c.hash = current_hash; c.line = start; c.body = g::store(body); add(c); last = cases.len - 1;
    }
}
fn line_at(pos: i64) -> i64 { var n: i64 = 1; for c in g::source[..pos] { if c == '\n' { n++; } } return n; }
fn literal(id: i64) -> g::Text {
    if id < 0 || fm::nodes[id].kind != fm::LITERAL { bad("documentation attributes/code require literal strings"); }
    let text = fm::nodes[id].text; var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
    let node, error = json::parse(g::view(text), doc, decoded); let value, ok = json::as_string(node);
    if error.len > 0 || !ok { bad("documentation requires JSON-compatible double-quoted literal strings"); } return g::store(value);
}
fn source_file(text: g::Text) {
    fm::load(g::view(text), g::view(current_file)); fm::sequence(0);
    var comment: u8[>..] = []; var first: i64 = 0; var previous_end: i64 = 0;
    for n in fm::nodes {
        if n.kind != fm::COMMENT { continue; } current_line = line_at(n.pos);
        let bytes = g::view(n.text);
        if starts_with(bytes, "///") {
            if comment.len > 0 && clean_space(g::source[previous_end..n.pos]).len > 0 { markdown(g::store(comment), first); comment.clear(); }
            if comment.len == 0 { first = current_line; } else { for c in g::source[previous_end..n.pos] { if c == '\n' { comment.push('\n'); } } }
            let offset = if bytes.len > 3 && bytes[3] == ' ' { 4 } else { 3 }; comment.append(bytes[offset..]); previous_end = n.pos + bytes.len; continue;
        }
        if comment.len > 0 { comment.push('\n'); markdown(g::store(comment), first); comment.clear(); }
        if starts_with(bytes, "/**") {
            var clean: u8[>..] = []; let body = g::store(bytes[3..bytes.len - 2]);
            for row in lines(body, current_line) { let b = g::view(row.text); var offset: i64 = 0; while offset < b.len && (b[offset] == ' ' || b[offset] == '\t') { offset++; } if offset < b.len && b[offset] == '*' { offset++; if offset < b.len && b[offset] == ' ' { offset++; } clean.append(b[offset..]); } else { clean.append(b); } clean.push('\n'); }
            markdown(g::store(clean), current_line);
        }
    }
    if comment.len > 0 { comment.push('\n'); markdown(g::store(comment), first); }
    for n in fm::nodes {
        if n.kind != fm::ELEMENT || !g::eq(n.name, "code") { continue; } current_line = line_at(n.pos);
        var language = g::Text {}; var id = g::Text {}; var a = n.attrs.head;
        while a >= 0 { let attr = fm::nodes[g::edges[a].value]; a = g::edges[a].next;
            if g::eq(attr.name, "id") { id = literal(attr.value); }
            if g::eq(attr.name, "class") && attr.value >= 0 && fm::nodes[attr.value].kind == fm::LITERAL {
                let value = literal(attr.value); let words = g::view(value); var start: i64 = 0;
                for b, i in words { if b == ' ' || i == words.len - 1 { let end = if b == ' ' { i } else { i + 1 }; let word = words[start..end]; if word == "language-goose" { language = g::store("goose"); } if word == "language-gsx" { language = g::store("gsx"); } start = i + 1; } }
            }
        }
        if language.len == 0 { continue; }
        if id.len == 0 { bad("unclassified inline code: add an id and registry verification entry"); }
        var index: i64 = -1; for entry, i in inline_cases { if g::same(entry.id, id) && g::same(entry.file, current_file) { index = i; } }
        if index < 0 { bad("inline code id has no verification entry for this source file"); }
        var body: u8[>..] = []; var p = n.children.head;
        while p >= 0 { let child = fm::nodes[g::edges[p].value]; p = g::edges[p].next;
            if child.kind == fm::TEXT { if clean_space(g::view(child.text)).len > 0 { bad("inline documentation code must use literal string interpolations"); } }
            else if child.kind == fm::GROUP && child.children.count == 1 { body.append(g::view(literal(g::edges[child.children.head].value))); }
            else { bad("inline documentation code cannot depend on runtime expressions"); }
        }
        var c = inline_cases[index]; c.language = language; c.line = current_line; c.hash = current_hash; c.body = g::store(body); add(c); inline_cases[index].used = true;
    }
}
fn member(out: u8[>..]&, key: const u8[:], value: g::Text) { out.push(','); json::format_key(out, key); json::format_string(out, g::view(value)); }
fn path(directory: g::Text, leaf: const u8[:]) -> g::Text { return g::cat(directory, g::store("/"), g::store(leaf)); }
fn save(file: g::Text, bytes: const u8[:]) { if !write_file_atomic(g::view(file), bytes) { bad("cannot write documentation test artifact"); } }
fn command(out: u8[>..]&, count: i64&, kind: const u8[:], argv: const g::Text[:]) {
    if count > 0 { out.push(','); } count++; out.append("{\"kind\":"); json::format_string(out, kind); out.append(",\"argv\":[");
    for arg, i in argv { if i > 0 { out.push(','); } json::format_string(out, g::view(arg)); } out.append("]}");
}
fn commands(out: u8[>..]&, c: Case, dir: g::Text, source: g::Text, compile_source: g::Text) {
    out.append(",\"commands\":["); var count: i64 = 0;
    if !g::eq(c.mode, "skip") {
        let goose = g::store("scripts/goose"); let native = path(dir, "native");
        if g::eq(c.language, "gsx") {
            var argv: g::Text[>..] = [g::store("scripts/gsxc"), source, g::store("--out"), dir, g::store("--namespace"), g::store("doctest_model"), g::store("--root"), c.root];
            // Stable repair IDs are structured diagnostic fields; the human
            // formatter need not repeat the code in its prose.
            if g::eq(c.mode, "reject") && g::diagnostic_help_for(g::view(c.diagnostic)).len > 0 { argv.push(g::store("--diagnostics")); argv.push(g::store("json")); }
            command(out, count, "transpile", argv);
            if !g::eq(c.mode, "reject") {
                command(out, count, "build", [goose, g::store("build"), g::store("--debug"), g::store("-o"), native, path(dir, "fixture.goose")]);
                command(out, count, "wasm", [g::store(".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"), path(dir, "client.goose"), g::store("--stdlib"), g::store(".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), g::store("-O2"), g::store("--wasm-max-pages"), g::store("256"), g::store("-o"), path(dir, "client.wasm")]);
            }
        } else if g::eq(c.mode, "reject") { command(out, count, "check", [goose, g::store("check"), compile_source]); }
        else { command(out, count, "build", [goose, g::store("build"), g::store("--debug"), g::store("-o"), native, compile_source]); }
        if g::eq(c.mode, "run") { command(out, count, "execute", [native]); }
        if c.preview { command(out, count, "preview", [native, path(dir, "preview.html"), path(dir, "preview.bin")]); }
    }
    out.push(']');
}
fn emit(directory: g::Text, config: g::Text, config_hash: g::Text) {
    if !make_dir(g::view(directory)) { bad("cannot create documentation output directory"); }
    var out: u8[>..] = []; out.append("{\"version\":1"); member(out, "config", config); member(out, "configSha256", config_hash); out.append(",\"cases\":[");
    for c, i in cases {
        let dir = path(directory, g::view(c.id)); if !make_dir(g::view(dir)) { bad("cannot create example directory"); }
        let source = path(dir, if g::eq(c.language, "goose") { "input.goose" } else { "input.gsx" });
        let code = g::cat(c.prefix, c.body, c.suffix); save(source, g::view(code));
        if g::eq(c.language, "gsx") {
            save(path(dir, "fixture.goose"), "import std;\nimport os;\nimport doctest_model;\nfn main() { var state = doctest_model::initial(); assert(doctest_model::valid(state)); var html: u8[>..] = []; doctest_model::html(html,state); let argv=args(); if argv.len==3 { let image:doctest_model::State[1]=[state]; assert(write_file(argv[1],html)); assert(write_file(argv[2],to_bytes(image))); } else { write_stdout(html); } }\n");
        }
        if c.preview {
            var preview: u8[>..] = []; preview.append("// Generated from a verified Markdown fence. Do not edit.\n"); preview.append(g::view(code));
            if !g::eq(c.root, "Page") { format(preview, "\nfn Page() { return <", g::view(c.root), " />; }\n"); }
            save(path(dir, "preview.gsx"), preview);
        }
        if i > 0 { out.push(','); } out.append("{\"id\":"); json::format_string(out, g::view(c.id));
        member(out, "mode", c.mode); member(out, "language", c.language); member(out, "file", c.file); member(out, "sourceSha256", c.hash);
        member(out, "component", c.component); member(out, "body", c.body); member(out, "prefix", c.prefix); member(out, "suffix", c.suffix); member(out, "root", c.root);
        member(out, "stdout", c.expected); member(out, "diagnostic", c.diagnostic); member(out, "reason", c.reason);
        member(out, "input", source); member(out, "inputSha256", digest(g::view(code))); member(out, "directory", dir);
        let compile_source = if c.whole_file && g::eq(c.language, "goose") && c.prefix.len == 0 && c.suffix.len == 0 { c.file } else { source };
        member(out, "compileSource", compile_source);
        format(out, ",\"preview\":", c.preview, ",\"line\":", c.line, ",\"assertStdout\":", c.has_expected, ",\"include\":", c.include); commands(out, c, dir, source, compile_source); out.push('}');
    }
    out.append("]}\n"); save(path(directory, "plan.json"), out);
    var display: u8[>..] = []; display.append("// Generated from the exact source inputs checked by gsdoc. Do not edit.\n");
    for c in cases {
        if c.component.len == 0 { continue; }
        if c.include { display.append(g::view(c.body)); display.push('\n'); }
        let composite = c.inline_block && g::eq(c.mode, "run") && c.has_expected;
        let source = if c.preview || composite { g::cat(c.component, g::store("Source")) } else { c.component };
        format(display, "fn ", g::view(source), "() { return (<code id=\"", g::view(c.id), "\" class=\"language-", g::view(c.language), "\">"); display.push('{'); json::format_string(display, g::view(c.body)); display.append("}</code>); }\n");
        if composite && !c.preview {
            format(display, "fn ", g::view(c.component), "() { return (<div class=\"docs-example-player\" data-example-player=\"", g::view(source), "\"><pre><", g::view(source), " /></pre><h3>Output</h3><pre><", g::view(c.component), "Output /></pre></div>); }\n");
        }
        if c.preview {
            format(display, "fn ", g::view(c.component), "() { signal preview=false;signal started=false;return(<div class=\"docs-example-player\" data-example-player=\"", g::view(source), "\"><div class=\"example-tabs\" role=\"group\" aria-label=\"Example view\"><button type=\"button\" class={preview ? \"example-tab\" : \"example-tab selected\"} aria-pressed={!preview} onClick={() => preview=false}>Code</button><button type=\"button\" class={preview ? \"example-tab selected\" : \"example-tab\"} aria-pressed={preview} onClick={() => {started=true;preview=true;}}>Preview</button><a href=\"/_docs/previews/", g::view(c.id), "\">Open demo ↗</a></div><section class={preview ? \"example-code-panel is-hidden\" : \"example-code-panel\"}><pre><", g::view(source), " /></pre></section><section class={preview ? \"example-preview-panel\" : \"example-preview-panel is-hidden\"}><p class=\"example-preview-context\">The lighter surface below is the live component from the source above.</p><div class=\"example-preview-host-label\"><span class=\"live-dot\" aria-hidden=\"true\"></span><strong>Live component</strong><span>Interactive output</span></div><div class=\"example-preview-host\"><iframe data-gandr-capture-output=\"true\" loading={started ? \"eager\" : \"lazy\"} title=\"Documentation preview\" src=\"/_docs/previews/", g::view(c.id), "\"></iframe></div></section></div>); }\n");
        }
    }
    for c in cases { if c.component.len > 0 && g::eq(c.mode, "run") && c.has_expected {
        format(display, "fn ", g::view(c.component), "Output() { return (<code id=\"", g::view(c.id), "-output\">"); display.push('{'); json::format_string(display, g::view(c.expected)); display.append("}</code>); }\n");
    } }
    save(path(directory, "snippets.gsx"), display); print("Extracted ", cases.len, " documentation examples");
}
fn registry(config: g::Text) -> g::Text[>..] {
    current_file = config; var bytes: u8[>..] = []; if !read_file(g::view(config), bytes) { bad("cannot read documentation registry"); }
    var doc: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(bytes, doc, decoded); if error.len > 0 { bad(error); } keys(root, "|version|files|inline|snippets|");
    if integer(root, "version") != 1 { bad("documentation registry version must be 1"); }
    let entries = json::member(root, "inline"); guard entries else { bad("missing inline array"); return []; } array(entries); var entry = entries.first;
    while entry { let c = metadata(entry); if c.file.len == 0 { bad("inline entry requires file"); } for old in inline_cases { if g::same(old.id, c.id) { bad("duplicate inline id"); } } inline_cases.push(c); entry .= entry.next; }
    let snippets = json::member(root, "snippets"); if snippets { array(snippets); var snippet = snippets.first; while snippet {
        var c = metadata(snippet); current_file = c.file; current_line = 1;
        if c.file.len == 0 || c.component.len == 0 { bad("source snippets require file and generated component name"); }
        for b, i in g::view(c.component) { if !g::name_char(b) || (i == 0 && !g::name_start(b)) { bad("invalid generated snippet component name"); } }
        for old in cases { if g::same(old.component, c.component) { bad("duplicate snippet component name"); } }
        var bytes: u8[>..] = []; if !read_file(g::view(c.file), bytes) || bytes.len > 65536 || !fm::valid_utf8(bytes) { bad("missing, oversized or invalid UTF-8 snippet source"); }
        let name = g::view(c.file);
        let lang = if ends_with(name, ".gsx") { "gsx" } else if ends_with(name, ".tsx") { "tsx" } else if ends_with(name, ".rs") { "rust" } else { "goose" };
        if (lang == "tsx" || lang == "rust") && !g::eq(c.mode, "skip") { bad("comparison snippets must use display-only skip mode"); }
        c.hash = digest(bytes); c.body = g::store(bytes); c.language = g::store(lang); c.whole_file = true; add(c); snippet .= snippet.next;
    } }
    let files = json::member(root, "files"); guard files else { bad("missing files array"); return []; } array(files); var file = files.first; var paths: g::Text[>..] = [];
    while file { let name, ok = json::as_string(file); if !ok { bad("registry files must be paths"); } let handle = g::store(name); for old in paths { if g::same(old, handle) { bad("duplicate registry file"); } } paths.push(handle); file .= file.next; }
    return paths;
}
fn extract(config: g::Text, directory: g::Text) {
    let paths = registry(config); var config_bytes: u8[>..] = []; if !read_file(g::view(config), config_bytes) { bad("cannot read registry"); } let hash = digest(config_bytes);
    for file in paths {
        current_file = file; current_line = 1; var source: u8[>..] = [];
        if !read_file(g::view(file), source) { bad("cannot read documentation source"); } if source.len > fm::LIMIT || !fm::valid_utf8(source) { bad("documentation source exceeds 8 MiB or is invalid UTF-8"); }
        current_hash = digest(source); let text = g::store(source);
        if ends_with(g::view(file), ".md") { markdown(text); } else if ends_with(g::view(file), ".goose") || ends_with(g::view(file), ".gsx") { source_file(text); } else { bad("documentation inputs must be .md, .goose or .gsx"); }
    }
    for c in inline_cases { if !c.used { current_file = c.file; bad("registry inline entry has no matching code element"); } }
    if cases.len == 0 { bad("registry contains no documentation examples"); } emit(directory, config, hash);
}
fn issue(valid: bool&, why: g::Text&, reason: g::Text) { if valid { why = reason; } valid = false; }
fn verify(plan_path: g::Text, observations_path: g::Text) {
    current_file = plan_path; var plan: u8[>..] = []; var observations: u8[>..] = [];
    if !read_file(g::view(plan_path), plan) || !read_file(g::view(observations_path), observations) { bad("cannot read verification inputs"); }
    var pd: json::Node[>..] = []; var ps: u8[>..] = []; var od: json::Node[>..] = []; var oscratch: u8[>..] = [];
    let p, pe = json::parse(plan, pd, ps); let o, oe = json::parse(observations, od, oscratch); if pe.len > 0 || oe.len > 0 { bad("invalid verification JSON"); }
    if integer(p, "version") != 1 || integer(o, "version") != 1 || !g::same(string(o, "planSha256", true), digest(plan)) { bad("observations do not match this plan"); }
    var config: u8[>..] = []; if !read_file(g::view(string(p, "config", true)), config) || !g::same(digest(config), string(p, "configSha256", true)) { bad("documentation registry changed since extraction"); }
    let examples = json::member(p, "cases"); let results = json::member(o, "cases"); guard examples && results else { bad("missing case observations"); return; } array(examples); array(results);
    var c = examples.first; var r = results.first; var failed: i64 = 0; var passed: i64 = 0; var skipped: i64 = 0;
    var report: u8[>..] = []; report.append("{\"version\":1"); member(report, "planSha256", digest(plan)); report.append(",\"cases\":["); var count: i64 = 0;
    while c {
        current_file = string(c, "file", true); current_line = integer(c, "line"); let id = string(c, "id", true); let mode = string(c, "mode", true); let language = string(c, "language", true); var valid = true; var why = g::Text {};
        var bytes: u8[>..] = []; if !read_file(g::view(current_file), bytes) || !g::same(digest(bytes), string(c, "sourceSha256", true)) { issue(valid, why, g::store("documentation source changed since extraction")); }
        bytes.clear(); if !read_file(g::view(string(c, "input", true)), bytes) || !g::same(digest(bytes), string(c, "inputSha256", true)) { issue(valid, why, g::store("compiled input changed since extraction")); }
        guard r else { bad("missing example observations"); return; } if !g::same(string(r, "id", true), id) { bad("reordered or mismatched example observations"); }
        let steps = json::member(r, "steps"); guard steps else { bad("missing step observations"); return; } array(steps); var step = steps.first; var required: g::Text[>..] = [];
        if !g::eq(mode, "skip") {
            required.push(g::store(if g::eq(language, "gsx") { "transpile" } else { if g::eq(mode, "reject") { "check" } else { "build" } }));
            if !g::eq(mode, "reject") { if g::eq(language, "gsx") { required.push(g::store("build")); required.push(g::store("wasm")); } if g::eq(mode, "run") { required.push(g::store("execute")); } let preview, ok = json::as_bool(json::member(c, "preview")); if !ok { bad("missing preview flag"); } if preview { required.push(g::store("preview")); } }
        }
        for expected, index in required {
            if !step { issue(valid, why, g::store("missing required compilation/execution step")); break; }
            let code = integer(step, "code"); let status = string(step, "status", true); let kind = string(step, "kind", true);
            if !g::same(kind, expected) || !g::eq(status, "exited") { issue(valid, why, g::store("wrong, timed-out or incomplete process step")); }
            let stdout = string(step, "stdout", true); let stderr = string(step, "stderr", true);
            if g::eq(mode, "reject") {
                let diagnostic = string(c, "diagnostic", true); let output = g::cat(stdout, stderr);
                if code <= 0 || find(g::view(output), g::view(diagnostic)) < 0 { issue(valid, why, g::store("expected compiler rejection and diagnostic did not occur")); }
            } else if code != 0 { issue(valid, why, g::cat(g::store("process failed: "), stderr, stdout)); }
            if g::eq(kind, "execute") {
                let assert_stdout, ok = json::as_bool(json::member(c, "assertStdout")); if !ok { bad("missing stdout assertion flag"); }
                if assert_stdout && !g::same(stdout, string(c, "stdout", true)) { issue(valid, why, g::store("stdout differs from documented expected output")); }
            }
            step .= step.next;
        }
        if step { issue(valid, why, g::store("unexpected extra process steps")); }
        let dir = string(c, "directory", true); var artifact_hash = g::Text {}; var wasm_hash = g::Text {};
        if !g::eq(mode, "skip") && !g::eq(mode, "reject") {
            bytes.clear(); if !read_file(g::view(path(dir, "native")), bytes) || bytes.len == 0 { issue(valid, why, g::store("successful build produced no native artifact")); } else { artifact_hash = digest(bytes); }
            if g::eq(language, "gsx") { bytes.clear(); if !read_file(g::view(path(dir, "client.wasm")), bytes) || bytes.len < 8 || bytes[..8] != WASM_HEADER { issue(valid, why, g::store("successful build produced no valid Wasm header")); } else { wasm_hash = digest(bytes); } }
        }
        let state = g::store(if !valid { "failed" } else { if g::eq(mode, "skip") { "skipped" } else { "passed" } });
        if !valid { failed++; var out: u8[>..] = []; format(out, g::view(current_file), ":", current_line, ": FAIL ", g::view(id), ": ", g::view(why), "\n"); write_stderr(out); } else if g::eq(mode, "skip") { skipped++; } else { passed++; }
        if count > 0 { report.push(','); } count++; report.append("{\"id\":"); json::format_string(report, g::view(id)); member(report, "status", state); member(report, "file", current_file); member(report, "sourceSha256", string(c, "sourceSha256", true)); member(report, "inputSha256", string(c, "inputSha256", true)); member(report, "nativeSha256", artifact_hash); member(report, "wasmSha256", wasm_hash); member(report, "reason", if g::eq(mode, "skip") { string(c, "reason", true) } else { why }); format(report, ",\"line\":", current_line, "}");
        c .= c.next; r .= r.next;
    }
    if r { bad("unexpected extra example observations"); }
    format(report, "],\"passed\":", passed, ",\"skipped\":", skipped, ",\"failed\":", failed, "}\n");
    var name: u8[>..] = []; format(name, g::view(plan_path), ".report.json"); save(g::store(name), report);
    print(passed, " documentation examples passed, ", skipped, " explicitly skipped, ", failed, " failed"); if failed > 0 { exit(1); }
}
fn load_source(file: const u8[:]) {
    g::filename.clear(); g::filename.append(file); g::source.clear(); if !read_file(file, g::source) { bad("cannot read source"); } g::position = 0; g::validate_utf8();
}
fn load_display(file: const u8[:]) {
    g::filename.clear(); g::filename.append(file); g::source.clear();
    if !read_file(file, g::source) { bad("cannot read generated documentation components"); }
    g::position = 0; g::validate_utf8(); g::parse();
}
fn references(out_file: const u8[:]) {
    var out: u8[>..] = []; out.append("{\"version\":1,\"components\":{"); var first = true;
    for component, index in g::components {
        let tree = g::nodes[component.tree];
        if !g::eq(tree.text, "code") && documentation::attribute(component.tree, "data-example-player").len == 0 { continue; }
        let code = documentation::component_code(component.name);
        if !first { out.push(','); } first = false; json::format_key(out, g::view(component.name)); out.push('[');
        for body, i in code {
            if i > 0 { out.push(','); } out.append("{\"body\":"); json::format_string(out, g::view(body));
            out.append(",\"language\":"); json::format_string(out, g::view(documentation::languages[i]));
            out.append(",\"file\":"); json::format_string(out, g::view(documentation::labels[i])); out.push('}');
        }
        out.push(']');
    }
    out.append("}}\n"); if !write_file_atomic(out_file, out) { bad("cannot write documentation source inventory"); }
}
fn sync_file(file: const u8[:], check: bool) {
    current_file = g::store(file); var raw: u8[>..] = []; if !read_file(file, raw) { bad("cannot read Markdown"); }
    let rows = lines(g::store(raw), 1); var out: u8[>..] = []; var i: i64 = 0;
    while i < rows.len {
        let row = g::view(rows[i].text); let clean = clean_space(row); let bytes = g::view(clean); current_line = rows[i].number;
        if starts_with(bytes, "<!-- gandr:example ") && ends_with(bytes, " -->") {
            var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let meta, error = json::parse(bytes[19..bytes.len - 4], nodes, decoded); if error.len > 0 { bad(error); }
            let ref, linked = json::as_string(json::member(meta, "ref"));
            let kind, has_kind = json::as_string(json::member(meta, "kind"));
            if linked && !(has_kind && kind == "illustration") {
                let expected = documentation::component_code(g::store(ref)); var count: i64 = 0; var closed = false;
                out.append(row); out.push('\n'); i++;
                while i < rows.len {
                    let line = g::view(rows[i].text); let clean_line = clean_space(line); let value = g::view(clean_line);
                    if value == "<!-- /gandr:example -->" { closed = true; out.append(line); out.push('\n'); i++; break; }
                    let width = fence(clean_line);
                    if width == 0 { out.append(line); out.push('\n'); i++; continue; }
                    if count >= expected.len { bad("too many example fences for registered source"); }
                    let body = g::view(expected[count]); count++;
                    var target = width; let body_lines = lines(g::store(body), 1);
                    for item in body_lines { target = max(target, fence(clean_space(g::view(item.text))) + 1); }
                    for x in target { out.push(value[0]); } out.append(value[width..]); out.push('\n'); out.append(body); if body.len == 0 || body[body.len - 1] != '\n' { out.push('\n'); }
                    let marker = value[0]; var end = false; i++;
                    while i < rows.len { let close = clean_space(g::view(rows[i].text)); let n = fence(close); i++; if n >= width && g::view(close)[0] == marker && clean_space(g::view(close)[n..]).len == 0 { end = true; break; } }
                    if !end { bad("unterminated source-linked fence"); }
                    for x in target { out.push(marker); } out.push('\n');
                }
                if !closed || count != expected.len { bad("source-linked example fence count differs"); }
                continue;
            }
        }
        let width = fence(clean);
        if width > 0 {
            let marker = bytes[0]; out.append(row); out.push('\n'); i++;
            while i < rows.len { let line = g::view(rows[i].text); let closing = clean_space(line); out.append(line); out.push('\n'); i++; let n = fence(closing); if n >= width && g::view(closing)[0] == marker && clean_space(g::view(closing)[n..]).len == 0 { break; } }
            continue;
        }
        out.append(row); out.push('\n'); i++;
    }
    if raw != out { if check { bad("source-linked Markdown is stale; run gsdoc sync"); } if !write_file_atomic(file, out) { bad("cannot sync Markdown"); } }
}
fn sync_path(file: const u8[:], check: bool) {
    var pending: g::Text[>..] = [g::store(file)]; var cursor: i64 = 0;
    while cursor < pending.len {
        let path = pending[cursor]; cursor++;
        if !is_dir(g::view(path)) { sync_file(g::view(path), check); continue; }
        var entries: u8[>..] = []; if !list_dir(g::view(path), entries) { bad("cannot list Markdown directory"); }
        let rows = lines(g::store(entries), 1);
        for row in rows { let name = g::view(row.text); if name.len == 0 || name[0] == '.' { continue; } let child = g::cat(path, g::store("/"), row.text); if is_dir(g::view(child)) || ends_with(g::view(child), ".md") { pending.push(child); } }
    }
}

fn main() {
    let argv = args();
    if argv.len >= 5 && (argv[1] == "sources" || argv[1] == "sync") {
        var check = false;
        for i in argv.len - 3 { let item = argv[i + 3]; if item == "--check" { check = true; } else { load_display(item); } }
        if argv[1] == "sources" { references(argv[2]); } else { sync_path(argv[2], check); } return;
    }
    if argv.len != 4 { write_stderr("Usage: gsdoc extract REGISTRY OUT | verify PLAN OBSERVATIONS | sources OUT DISPLAY.gsx EXAMPLES.gsx | sync DOCS DISPLAY.gsx EXAMPLES.gsx [--check]\n"); exit(2); }
    if argv[1] == "extract" { extract(g::store(argv[2]), g::store(argv[3])); } else if argv[1] == "verify" { verify(g::store(argv[2]), g::store(argv[3])); } else { bad("unknown gsdoc operation"); }
}
