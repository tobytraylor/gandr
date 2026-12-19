// Compiler-owned stdio LSP. Only native framing/process mechanics live in C.
namespace language_server;
import std;
import os;
import json;
import text from "../runtime/tasks/third_party/goose_text";
import common;

extern fn gandr_lsp_cwd(out: u8[:]) -> i64;
extern fn gandr_lsp_read(out: u8[:]) -> i64;
extern fn gandr_lsp_flush();
extern fn gandr_lsp_fork() -> i64;
extern fn gandr_lsp_collect(out: u8[:]) -> i64;
extern fn gandr_lsp_format_start(input: const u8[:], path: const u8[:], width: i64, tabs: i64, print_width: i64) -> i64;
struct Document { uri: u8[..8192] = [], path: u8[..8192] = [], body: u8[..262144] = [], version: i64 = 0, opened: bool = false, warned: bool = false }
var documents:  Document[16] = [Document {}; 16];
var includes:   u8[][>..]    = [];
var root_name:  u8[>..]      = [];
var active:     bool         = false;
var query_kind: i32          = 0; var query_line: i64 = 0; var query_character: i64 = 0;
fn query_requested() -> bool { return query_kind != 0; }
fn set_query(kind: i32, line: i64, character: i64) { query_kind = kind; query_line = line; query_character = character; }
fn clear_query() { query_kind = 0; }
fn identifier(c: u8) -> bool { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_'; }
fn hex_digit(value: i64) -> u8 { return if value < 10 { ('0' + value) as u8 } else { ('A' + value - 10) as u8 }; }
fn file_uri(path: const u8[:]) -> u8[>..] { var out: u8[>..] = []; out.append("file://"); for c in path { if (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '/' || c == '-' || c == '_' || c == '.' || c == '~' { out.push(c); } else { out.push('%'); out.push(hex_digit(c >> 4)); out.push(hex_digit(c & 15)); } } return out; }
fn cursor_byte(line: const u8[:], target: i64) -> i64 {
    var units: i64 = 0; var i: i64 = 0;
    while i < line.len && units < target { let c = line[i]; let width = if c < 0x80 { 1 } else if c < 0xf0 { 1 } else { 2 }; units += width; i += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 }; }
    return i;
}
fn definition_json(component_index: i64) -> u8[>..] {
    var out: u8[>..] = []; if component_index < 0 { out.append("[]"); return out; }
    let component = gs::components[component_index];
    var source: u8[>..] = []; let current_file = gs::store(gs::filename);
    if gs::same(component.origin_file, current_file) { source.append(gs::source); } else if component.tree >= 0 { source.append(gs::view(gs::nodes[component.tree].source_text)); }
    let name_position = component.name_pos;
    if component.origin_file.len == 0 || name_position < 0 || name_position + component.name.len > source.len { out.append("[]"); return out; }
    if source[name_position..name_position + component.name.len] != gs::view(component.name) { out.append("[]"); return out; }
    var line: i64 = 0; var line_start: i64 = 0; var at: i64 = 0;
    while at < name_position { if source[at] == '\n' { line++; line_start = at + 1; } at++; }
    var units: i64 = 0; at = line_start; while at < name_position { let c = source[at]; units += if c < 0x80 || c < 0xf0 { 1 } else { 2 }; at += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 }; }
    var end_units = units; let name = gs::view(component.name); for c in name { end_units += 1; }
    out.append("[{\"uri\":"); let origin_text = component.origin_file; let uri = file_uri(gs::view(origin_text)); json::format_string(out, uri); format(out, ",\"range\":{\"start\":{\"line\":", line, ",\"character\":", units, "},\"end\":{\"line\":", line, ",\"character\":", end_units, "}}}]"); return out;
}
// Flat SymbolInformation is a standard documentSymbol result. Reuse exact
// compiler definition locations; imported components belong to their own file.
fn document_symbols_json() -> u8[>..] {
    var out: u8[>..] = []; out.push('['); var first = true;
    let current = gs::store(gs::filename);
    for component, index in gs::components {
        if !gs::same(component.origin_file, current) { continue; }
        let locations = definition_json(index); if locations.len <= 2 { continue; }
        if !first { out.push(','); } first = false;
        out.append("{\"name\":"); json::format_string(out, gs::view(component.name));
        out.append(",\"kind\":12,\"location\":"); out.append(locations[1..locations.len - 1]); out.push('}');
    }
    out.push(']'); return out;
}
fn query_json() -> u8[>..] {
    if query_kind == 4 { return document_symbols_json(); }
    var out: u8[>..] = [];
    if query_kind == 1 {
        out.append("{\"items\":["); var first = true; var count: i64 = 0;
        for component in gs::components { if count >= 64 { break; } if !first { out.push(','); } first = false; out.append("{\"label\":"); json::format_string(out, gs::view(component.name)); out.append(",\"kind\":7}"); count++; }
        let incomplete = count >= 64 && gs::components.len > count; out.append(if incomplete { "],\"isIncomplete\":true}" } else { "],\"isIncomplete\":false}" }); return out;
    }
    var line: u8[>..] = []; var current: i64 = 0; var start: i64 = 0;
    while current < query_line && start < gs::source.len { if gs::source[start] == '\n' { current++; } start++; }
    var finish = start; while finish < gs::source.len && gs::source[finish] != '\n' { finish++; } line.append(gs::source[start..finish]); let source_offset = start + cursor_byte(line, query_character);
    var found: i64 = -1; let current_file = gs::store(gs::filename);
    for component, component_index in gs::components {
        if gs::same(component.origin_file, current_file) && source_offset >= component.name_pos && source_offset < component.name_pos + gs::view(component.name).len { found = component_index; break; }
        for node in gs::nodes { if node.kind == gs::ELEMENT && gs::same(node.file, current_file) && gs::same(node.text, component.name) && source_offset >= node.pos && source_offset < node.pos + node.text.len { found = component_index; break; } }
        if found >= 0 { break; }
    }
    if query_kind == 3 { return definition_json(found); }
    if found < 0 { out.append("null"); return out; }
    let component = gs::components[found]; let name = gs::view(component.name); var contents: u8[>..] = []; contents.append("**"); contents.append(name); contents.append("**"); if component.props.count > 0 { contents.append("\n\nProps: "); var p = component.props.head; var first = true; while p >= 0 { if !first { contents.append(", "); } first = false; let prop = gs::nodes[gs::edges[p].value]; contents.append(gs::view(prop.text)); contents.append(": "); contents.append(gs::view(gs::type_name(prop.a as i32))); p = gs::edges[p].next; } } out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
    out.append("null"); return out;
}
// Formatting is structural and uses the same verified engine as gsxfmt. It
// runs in a private worker, not through semantic analysis or generated output.
fn format_document(index: i64, width: i64, tabs: bool, print_width: i64) {
    let original = documents[index].body;
    if gandr_lsp_format_start(original, documents[index].path, width, if tabs { 1 } else { 0 }, print_width) < 0 { exit(2); }
    var output_bytes: u8[524288] = [0; 524288];
    let size = gandr_lsp_collect(output_bytes);
    if size < 0 || !text::valid_utf8(output_bytes[..size]) { exit(2); }
    let formatted = output_bytes[..size];
    if formatted == original { write_stdout("[]\n"); return; }
    var line: i64 = 0; var character: i64 = 0; var at: i64 = 0;
    while at < original.len {
        let byte = original[at];
        if byte == 13 { line++; character = 0; at++; if at < original.len && original[at] == 10 { at++; } }
        else if byte == 10 { line++; character = 0; at++; }
        else { character += if byte >= 0xf0 { 2 } else { 1 }; at += if byte < 0x80 { 1 } else if byte < 0xe0 { 2 } else if byte < 0xf0 { 3 } else { 4 }; }
    }
    var out: u8[>..] = [];
    format(out, "[{\"range\":{\"start\":{\"line\":0,\"character\":0},\"end\":{\"line\":", line, ",\"character\":", character, "}},\"newText\":");
    json::format_string(out, formatted); out.append("}]\n"); write_stdout(out);
}
var working_directory: u8[>..] = [];
fn string(n: json::Node?, key: const u8[:]) -> u8[>..] { let value, ok = json::as_string(json::member(n, key)); var out: u8[>..] = []; if ok { out.append(value); } return out; }
fn hex(c: u8) -> i64 { if c >= '0' && c <= '9' { return c - '0'; } if c >= 'a' && c <= 'f' { return c - 'a' + 10; } if c >= 'A' && c <= 'F' { return c - 'A' + 10; } return -1; }
fn file_path(uri: const u8[:]) -> u8[>..] {
    var result: u8[>..] = []; if !starts_with(uri, "file:///") { return result; } var i: i64 = 7;
    while i < uri.len { var c = uri[i]; if c == '%' { if i + 2 >= uri.len { result.clear(); return result; } let a = hex(uri[i + 1]); let b = hex(uri[i + 2]); if a < 0 || b < 0 { result.clear(); return result; } c = (a * 16 + b) as u8; i += 2; } if c < 32 || c == 127 || c == '\\' { result.clear(); return result; } result.push(c); i++; }
    if find(result, "/../") >= 0 || ends_with(result, "/..") || find(result, "/./") >= 0 || !text::valid_utf8(result) { result.clear(); }
    return result;
}
fn read_overlay(path: const u8[:], out: u8[>..]&) -> bool {
    if !active { return false; }
    for doc in documents { if doc.opened && doc.path == path { out.append(doc.body); return true; } }
    return false;
}
fn send(body: const u8[:]) { write_stdout(str("Content-Length: ", body.len, "\r\n\r\n")); write_stdout(body); gandr_lsp_flush(); }
fn id_json(node: json::Node?) -> u8[>..] {
    var out: u8[>..] = []; guard node else { out.append("null"); return out; }
    match node.val { Int value => format(out, value.v), Str value => json::format_string(out, value.s), _ => out.append("null") }; return out;
}
fn answer(id: const u8[:], result: const u8[:]) { send(str("{\"jsonrpc\":\"2.0\",\"id\":", id, ",\"result\":", result, "}")); }
fn error(id: const u8[:], code: i64, message: const u8[:]) { var out: u8[>..] = []; format(out, "{\"jsonrpc\":\"2.0\",\"id\":", id, ",\"error\":{\"code\":", code, ",\"message\":"); json::format_string(out, message); out.append("}}"); send(out); }
fn log(message: const u8[:]) { var out: u8[>..] = []; out.append("{\"jsonrpc\":\"2.0\",\"method\":\"window/logMessage\",\"params\":{\"type\":2,\"message\":"); json::format_string(out, message); out.append("}}"); send(out); }
fn publish(index: i64, diagnostics: const u8[:], version: bool = true) {
    var out: u8[>..] = []; out.append("{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/publishDiagnostics\",\"params\":{\"uri\":"); json::format_string(out, documents[index].uri);
    if version { format(out, ",\"version\":", documents[index].version); } format(out, ",\"diagnostics\":", diagnostics, "}}"); send(out);
}
fn point(line: i64, column: i64) -> u8[>..] { return str("{\"start\":{\"line\":", line, ",\"character\":", column, "},\"end\":{\"line\":", line, ",\"character\":", column, "}}"); }
fn diagnose(index: i64) {
    let child = gandr_lsp_fork(); if child == 0 { analyze_document(documents[index].path); gandr_lsp_flush(); exit(0); }
    var buffer:  u8[524288] = [0; 524288]; let length = if child > 0 { gandr_lsp_collect(buffer) } else { -1 };
    var message: u8[>..]    = []; var code: u8[>..] = []; var line: i64 = 0; var column: i64 = 0;
    if length < 0 { message.append("Compiler analysis did not complete within the native worker limit"); }
    else {
        var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let result, parse_error = json::parse(buffer[..length], nodes, decoded);
        if parse_error.len > 0 { message.append("Compiler analysis returned an invalid diagnostic"); }
        else {
            let ok, valid = json::as_bool(json::member(result, "ok")); if valid && ok {
                let semantic, known = json::as_bool(json::member(result, "semantic"));
                if known && !semantic && !documents[index].warned { log("Parsed declarations; semantic checking requires an open consuming zero-prop entry"); documents[index].warned = true; }
                publish(index, "[]"); return;
            }
            message.append(string(result, "message")); code.append(string(result, "code"));
            let location = json::member(result, "location"); let file = string(location, "file");
            let source_line, line_ok = json::as_i64(json::member(location, "line")); let source_column, column_ok = json::as_i64(json::member(location, "column"));
            if file == documents[index].path && line_ok && column_ok && source_line > 0 && source_column > 0 {
                line = source_line - 1; let excerpt = string(json::member(result, "excerpt"), "text"); var points: i64 = 0;
                for c in excerpt { if (c & 0xc0) == 0x80 { continue; } if points >= source_column - 1 { break; } column += if c >= 0xf0 { 2 } else { 1 }; points++; }
            } else if file.len > 0 && file != documents[index].path { message.append(str(" (in ", file)); if line_ok { format(message, ":", source_line); } message.push(')'); }
            let hint = string(result, "hint"); if hint.len > 0 { message.append(str("\n", hint)); }
        }
    }
    if message.len == 0 { message.append("Compiler check failed"); }
    var diagnostics: u8[>..] = []; format(diagnostics, "[{\"range\":", point(line, column), ",\"severity\":1,\"source\":\"gandr\",\"message\":"); json::format_string(diagnostics, message);
    if code.len > 0 { diagnostics.append(",\"code\":"); json::format_string(diagnostics, code); } diagnostics.append("}]"); publish(index, diagnostics);
}
fn find_document(uri: const u8[:]) -> i64 { for doc, i in documents { if doc.opened && doc.uri == uri { return i; } } return -1; }
fn changed_document(params: json::Node?, opening: bool) {
    let description = json::member(params, "textDocument"); let uri = string(description, "uri"); let version, version_ok = json::as_i64(json::member(description, "version"));
    let path = file_path(uri); if !version_ok || uri.len > 8192 || path.len == 0 || path.len > 8192 || !ends_with(path, ".gsx") { log("GSX diagnostics require a local file URI and document version"); return; }
    var index = find_document(uri); if index < 0 && !opening { return; }
    if opening && index >= 0 { log("document already open"); return; }
    if index < 0 { for doc, i in documents { if !doc.opened { index = i; break; } } }
    if index < 0 { log("the first LSP profile supports16 open GSX documents"); return; }
    if !opening && version <= documents[index].version { return; }
    var body: u8[>..] = [];
    if opening { let bytes, ok = json::as_string(json::member(description, "text")); if !ok { log("open requires document text"); return; } body.append(bytes); }
    else {
        let changes = json::member(params, "contentChanges"); guard changes else { return; }
        let change = changes.first; if !change || change.next || json::member(change, "range") { log("the compiler LSP requires full-document changes"); return; }
        let bytes, ok = json::as_string(json::member(change, "text")); if !ok { return; } body.append(bytes);
    }
    if body.len > 262144 || !text::valid_utf8(body) { log("document must be valid UTF-8 and at most256 KiB"); return; }
    documents[index].uri.clear(); documents[index].uri.append(uri); documents[index].path.clear(); documents[index].path.append(path);
    documents[index].body.clear(); documents[index].body.append(body); documents[index].version = version; documents[index].opened = true;
    // Recheck open roots too: an unsaved imported component can affect them.
    for doc, i in documents { if doc.opened { diagnose(i); } }
}
fn run() {
    active = true; var cwd: u8[8192] = [0; 8192]; let cwd_length = gandr_lsp_cwd(cwd); if cwd_length <= 0 { write_stderr("cannot read language-server working directory\n"); exit(2); } working_directory.append(cwd[..cwd_length]);
    let argv = args(); var i: i64 = 2;
    while i < argv.len { if argv[i] == "--include" && i + 1 < argv.len { includes.push(argv[i + 1]); i += 2; continue; } if argv[i] == "--root" && i + 1 < argv.len { root_name.append(argv[i + 1]); i += 2; continue; } write_stderr("gsxc --lsp accepts --include FILE and --root NAME\n"); exit(2); }
    var initialized = false; var stopped = false;
    loop {
        var input: u8[1048576]     = [0; 1048576]; let length = gandr_lsp_read(input); if length == 0 { return; } if length < 0 { write_stderr("invalid or oversized LSP frame\n"); exit(2); }
        var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let request, parse_error = json::parse(input[..length], nodes, decoded);
        if parse_error.len > 0 { error("null", -32700, "Invalid JSON"); continue; }
        let id_node = json::member(request, "id"); let id = id_json(id_node); let method = string(request, "method"); let params = json::member(request, "params");
        if string(request, "jsonrpc") != "2.0" || method.len == 0 { error(id, -32600, "Invalid JSON-RPC request"); continue; }
        if method == "exit" { if !stopped { exit(1); } return; }
        if method == "initialize" {
            if initialized { error(id, -32600, "Already initialized"); continue; } initialized = true;
            answer(id, "{\"capabilities\":{\"positionEncoding\":\"utf-16\",\"textDocumentSync\":{\"openClose\":true,\"change\":1},\"completionProvider\":{\"triggerCharacters\":[\"<\"]},\"hoverProvider\":true,\"definitionProvider\":true,\"documentSymbolProvider\":true,\"documentFormattingProvider\":true},\"serverInfo\":{\"name\":\"Gandr compiler\",\"version\":\"0.1\"}}"); continue;
        }
        if !initialized { if id_node { error(id, -32002, "Server not initialized"); } continue; }
        if stopped { if id_node { error(id, -32600, "Server is shutting down"); } continue; }
        if method == "shutdown" { stopped = true; answer(id, "null"); continue; }
        if method == "initialized" || method == "$/cancelRequest" || method == "$/setTrace" { continue; }
        if method == "textDocument/didOpen" { changed_document(params, true); continue; }
        if method == "textDocument/didChange" { changed_document(params, false); continue; }
        if method == "textDocument/didClose" {
            let index = find_document(string(json::member(params, "textDocument"), "uri")); if index >= 0 { publish(index, "[]", false); documents[index].opened = false; documents[index].body.clear(); }
            for doc, i in documents { if doc.opened { diagnose(i); } } continue;
        }
        if method == "textDocument/formatting" {
            let index = find_document(string(json::member(params, "textDocument"), "uri"));
            if index < 0 { answer(id, "[]"); continue; }
            let options = json::member(params, "options");
            let width, width_ok = json::as_i64(json::member(options, "tabSize"));
            let spaces, spaces_ok = json::as_bool(json::member(options, "insertSpaces"));
            let requested = json::member(options, "printWidth"); var print_width: i64 = 80;
            if requested { let value, ok = json::as_i64(requested); if !ok || value < 40 || value > 240 { error(id, -32602, "printWidth must be an integer from 40 to 240"); continue; } print_width = value; }
            if !width_ok || width < 1 || width > 8 || !spaces_ok { error(id, -32602, "formatting requires tabSize from 1 to 8 and boolean insertSpaces"); continue; }
            let child = gandr_lsp_fork(); if child == 0 { format_document(index, width, !spaces, print_width); gandr_lsp_flush(); exit(0); }
            var buffer: u8[524288] = [0; 524288]; let length = if child > 0 { gandr_lsp_collect(buffer) } else { -1 };
            if length > 0 && buffer[0] == '[' { let size = if buffer[length - 1] == '\n' { length - 1 } else { length }; answer(id, buffer[..size]); }
            else { log("Formatting produced no safe edit; document left unchanged"); answer(id, "[]"); }
            continue;
        }
        if method == "textDocument/completion" || method == "textDocument/hover" || method == "textDocument/definition" || method == "textDocument/documentSymbol" {
            let document = json::member(params, "textDocument"); let uri = string(document, "uri"); let index = find_document(uri);
            if index < 0 { answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/documentSymbol" { "[]" } else { "null" }); continue; }
            let position = json::member(params, "position"); let line, line_ok = json::as_i64(json::member(position, "line")); let character, character_ok = json::as_i64(json::member(position, "character"));
            if method != "textDocument/documentSymbol" && (!line_ok || !character_ok || line < 0 || character < 0) { answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/documentSymbol" { "[]" } else { "null" }); continue; }
            set_query(if method == "textDocument/documentSymbol" { 4 } else if method == "textDocument/completion" { 1 } else if method == "textDocument/definition" { 3 } else { 2 }, line, character);
            let child = gandr_lsp_fork(); if child == 0 { analyze_document(documents[index].path); gandr_lsp_flush(); exit(0); }
            let completed_kind = query_kind;
            var buffer: u8[524288] = [0; 524288]; let length = if child > 0 { gandr_lsp_collect(buffer) } else { -1 }; clear_query();
            if length > 0 {
                let size = if buffer[length - 1] == '\n' { length - 1 } else { length };
                let payload = buffer[..size];
                // The analyzer also emits diagnostic objects on failure.  They
                // are publishDiagnostics input, never query results.
                let valid = if completed_kind == 1 { starts_with(payload, "{\"items\":[") } else if completed_kind == 2 { starts_with(payload, "null") || starts_with(payload, "{\"contents\":") } else { starts_with(payload, "[") };
                if size > 0 && valid { answer(id, payload); continue; }
            }
            answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/documentSymbol" { "[]" } else { "null" }); continue;
        }
        if id_node { error(id, -32601, "Method not supported by this LSP profile"); }
    }
}
