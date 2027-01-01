// Compiler-owned stdio LSP. Only native framing/process mechanics live in C.
namespace language_server;
import std;
import os;
import json;
import text from "../runtime/tasks/third_party/goose_text";
import common;
import async;
import completion_context;
import completion_projection;

extern fn gandr_lsp_cwd(out: u8[:]) -> i64;
extern fn gandr_lsp_read(out: u8[:]) -> i64;
extern fn gandr_lsp_was_deferred() -> i64;
extern fn gandr_lsp_flush();
extern fn gandr_lsp_fork() -> i64;
extern fn gandr_lsp_collect(out: u8[:], status: i32&) -> i64;
extern fn gandr_lsp_take_input(out: u8[:]) -> i64;
extern fn gandr_lsp_defer_input(input: const u8[:]) -> i64;
extern fn gandr_lsp_abort() -> i64;
extern fn gandr_lsp_format_start(input: const u8[:], path: const u8[:], width: i64, tabs: i64, print_width: i64) -> i64;
struct Document { uri: u8[..8192] = [], path: u8[..8192] = [], body: u8[..262144] = [], version: i64 = 0, opened: bool = false, warned: bool = false }
var documents:                    Document[16] = [Document {}; 16];
var includes:                     u8[][>..]    = [];
var root_name:                    u8[>..]      = [];
var active:                       bool         = false;
var completion_source:            u8[>..]      = [];
var completion_projected_body:    u8[>..]      = [];
var completion_projection_path:   u8[>..]      = [];
var completion_projection_active: bool         = false;
var completion_edit_json:         u8[>..]      = [];
// Profile inputs are analysis-only.  The LSP reuses the normal async parser
// and type/lowering checks, but never emits a generated application.
var profile_async:     bool    = false; var profile_async_view: bool = false; var profile_actions: bool = false;
var profile_stream:    bool    = false; var profile_native_host: bool = false;
var profile_colocated: bool    = false;
var profile_functions: u8[>..] = []; var profile_support: u8[>..] = [];
var profile_server:    u8[>..] = []; var profile_support_name: u8[>..] = [];
var profile_timeout:   i64     = 1000; var profile_timeout_seen: bool = false;
var working_directory: u8[>..] = [];
fn profile_path(value: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if value.len == 0 { return out; }
    let absolute = value[0] == '/'; var start: i64 = 0;
    if absolute { while start < value.len && value[start] == '/' { start++; } }
    let owner_text: u8[>..] = if absolute { "/__lsp__.gsx" } else { str(working_directory, "/__lsp__.gsx") };
    let owner = gs::store(owner_text);
    let resolved = gs::module_join(owner, gs::store(value[start..])); out.append(gs::view(resolved)); return out;
}
var query_kind:        i32     = 0; var query_line: i64 = 0; var query_character: i64 = 0; var query_include_declaration: bool = false;
var active_request_id: u8[>..] = [];
struct DeferredMeta { has_id: bool = false, canceled: bool = false, id_offset: i64 = 0, id_len: i64 = 0 }
var deferred_meta: DeferredMeta[16] = [DeferredMeta {}; 16]; var deferred_id_bytes: u8[>..] = []; var deferred_meta_head: i64 = 0; var deferred_meta_count: i64 = 0;
fn deferred_compact() {
    var compacted: u8[>..] = [];
    for offset in deferred_meta_count { let slot = (deferred_meta_head + offset) % 16; var meta = deferred_meta[slot]; if meta.id_len > 0 { let start = compacted.len; compacted.append(deferred_id_bytes[meta.id_offset..meta.id_offset + meta.id_len]); meta.id_offset = start; deferred_meta[slot] = meta; } }
    deferred_id_bytes.clear(); deferred_id_bytes.append(compacted);
}
fn deferred_add(request: json::Node?) -> bool {
    if deferred_meta_count >= 16 { return false; }
    let slot = (deferred_meta_head + deferred_meta_count) % 16; var meta = DeferredMeta {}; var stored_id: u8[>..] = [];
    let method = string(request, "method"); let eligible = string(request, "jsonrpc") == "2.0" &&
        (method == "textDocument/completion" || method == "textDocument/signatureHelp" || method == "textDocument/hover" || method == "textDocument/definition" || method == "textDocument/references" || method == "textDocument/documentSymbol" || method == "textDocument/onTypeFormatting" || method == "textDocument/formatting");
    let id_node = json::member(request, "id");
    if eligible && id_node { match id_node.val { Int => { stored_id.append(id_json(id_node)); meta.has_id = true; }, Str => { stored_id.append(id_json(id_node)); meta.has_id = true; }, _ => {} } }
    if deferred_meta_count == 0 { deferred_id_bytes.clear(); }
    if deferred_id_bytes.len + stored_id.len > 16777216 { deferred_compact(); }
    if deferred_id_bytes.len + stored_id.len > 16777216 { return false; }
    if stored_id.len > 0 { meta.id_offset = deferred_id_bytes.len; meta.id_len = stored_id.len; deferred_id_bytes.append(stored_id); }
    deferred_meta[slot] = meta; deferred_meta_count++; return true;
}
fn deferred_mark_cancel(id: const u8[:]) -> bool {
    if id.len == 0 { return false; }
    for offset in deferred_meta_count {
        let slot = (deferred_meta_head + offset) % 16; let meta = deferred_meta[slot]; var same = meta.has_id && meta.id_len == id.len;
        if same { for c, i in id { if deferred_id_bytes[meta.id_offset + i] != c { same = false; } } }
        if same { deferred_meta[slot].canceled = true; return true; }
    }
    return false;
}
fn deferred_take(id: u8[>..]&, canceled: bool&) -> bool {
    if deferred_meta_count == 0 { return false; }
    let meta = deferred_meta[deferred_meta_head]; if meta.id_len > 0 { id.append(deferred_id_bytes[meta.id_offset..meta.id_offset + meta.id_len]); } canceled = meta.canceled;
    deferred_meta[deferred_meta_head] = DeferredMeta {}; deferred_meta_head = (deferred_meta_head + 1) % 16; deferred_meta_count--; return true;
}
fn query_requested() -> bool { return query_kind != 0; }
fn set_query(kind: i32, line: i64, character: i64) { query_kind = kind; query_line = line; query_character = character; }
fn clear_query() { query_kind = 0; query_include_declaration = false; }
fn identifier(c: u8) -> bool { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_'; }
fn hex_digit(value: i64) -> u8 { return if value < 10 { ('0' + value) as u8 } else { ('A' + value - 10) as u8 }; }
fn file_uri(path: const u8[:]) -> u8[>..] { var out: u8[>..] = []; out.append("file://"); for c in path { if (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '/' || c == '-' || c == '_' || c == '.' || c == '~' { out.push(c); } else { out.push('%'); out.push(hex_digit(c >> 4)); out.push(hex_digit(c & 15)); } } return out; }
fn cursor_byte(line: const u8[:], target: i64) -> i64 {
    var units: i64 = 0; var i: i64 = 0;
    while i < line.len && units < target { let c = line[i]; let width = if c < 0x80 { 1 } else if c < 0xf0 { 1 } else { 2 }; units += width; i += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 }; }
    return i;
}
// Convert an LSP UTF-16 character to a byte offset without silently clamping
// malformed edit ranges.  A position in the middle of a non-BMP surrogate pair
// is not a valid UTF-16 boundary for a source edit.
fn cursor_byte_strict(line: const u8[:], target: i64, valid: bool&) -> i64 {
    valid = false; if target < 0 { return 0; }
    var units: i64 = 0; var i: i64 = 0;
    while i < line.len {
        let c = line[i]; let width = if c < 0x80 { 1 } else if c < 0xf0 { 1 } else { 2 };
        let bytes = if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
        if units == target { valid = true; return i; }
        if units + width > target { return 0; }
        units += width; i += bytes;
    }
    if units == target { valid = true; return i; }
    return 0;
}
fn document_byte(body: const u8[:], line: i64, character: i64, valid: bool&) -> i64 {
    valid = false; if line < 0 || character < 0 { return 0; }
    var current: i64 = 0; var start: i64 = 0; var at: i64 = 0;
    while at < body.len && current < line {
        if body[at] == '\r' { current++; at++; if at < body.len && body[at] == '\n' { at++; } start = at; continue; }
        if body[at] == '\n' { current++; start = at + 1; }
        at++;
    }
    if current != line { return 0; }
    // LSP line coordinates stop before either byte of a CRLF terminator; the
    // carriage return is not editable line content.
    var finish = start; while finish < body.len && body[finish] != '\n' && body[finish] != '\r' { finish++; }
    let position = cursor_byte_strict(body[start..finish], character, valid);
    if !valid { return 0; }
    return start + position;
}
fn apply_document_changes(params: json::Node?, original: const u8[:], updated: u8[>..]&) -> bool {
    let changes = json::member(params, "contentChanges"); if !changes { return false; }
    match changes.val { Arr => {}, _ => { return false; } }
    var change = changes.first; if !change { return false; }
    updated.append(original);
    change .= changes.first;
    while change {
        match change.val { Obj => {}, _ => { return false; } }
        let replacement, replacement_ok = json::as_string(json::member(change, "text")); if !replacement_ok || !text::valid_utf8(replacement) { return false; }
        let range .= json::member(change, "range");
        if !range {
            if replacement.len > 262144 { return false; }
            updated.clear(); updated.append(replacement);
        } else {
            let start_node .= json::member(range, "start"); let end_node .= json::member(range, "end");
            let start_line, start_line_ok = json::as_i64(json::member(start_node, "line")); let start_char, start_char_ok = json::as_i64(json::member(start_node, "character"));
            let end_line, end_line_ok = json::as_i64(json::member(end_node, "line")); let end_char, end_char_ok = json::as_i64(json::member(end_node, "character"));
            if !start_line_ok || !start_char_ok || !end_line_ok || !end_char_ok { return false; }
            var start_valid = false; var end_valid = false; let start = document_byte(updated, start_line, start_char, start_valid); let end = document_byte(updated, end_line, end_char, end_valid);
            if !start_valid || !end_valid || end < start { return false; }
            if updated.len - (end - start) + replacement.len > 262144 { return false; }
            var next: u8[>..] = []; next.append(updated[..start]); next.append(replacement); next.append(updated[end..]); updated.clear(); updated.append(next);
        }
        if updated.len > 262144 { return false; }
        change .= change.next;
    }
    return true;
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
recursive fn outline_async_body(body: gs::List, container: gs::Text, out: u8[>..]&, first: bool&, depth: i64 = 0) {
    if depth > 16 { return; }
    var edge = body.head;
    while edge >= 0 {
        let node = gs::nodes[gs::edges[edge].value];
        if node.kind == async_compiler::LET && node.member_name_pos >= 0 { outline_symbol(out, first, node.text, node.member_name_pos, if node.b == 1 { 13 } else { 14 }, container); }
        if node.kind == async_compiler::LOOP && !node.flag && node.member_name_pos >= 0 { outline_symbol(out, first, node.text, node.member_name_pos, 13, container); }
        if node.kind == async_compiler::BRANCH { outline_async_body(node.list, container, out, first, depth + 1); outline_async_body(node.attrs, container, out, first, depth + 1); }
        else if node.kind == async_compiler::LOOP { outline_async_body(node.list, container, out, first, depth + 1); }
        edge = gs::edges[edge].next;
    }
}
// Flat SymbolInformation is a standard documentSymbol result. Reuse exact
// compiler definition locations; imported components belong to their own file.
fn document_symbols_json() -> u8[>..] {
    var out: u8[>..] = []; out.push('['); var first = true;
    let current = gs::store(gs::filename);
    for function in async_compiler::functions {
        if !gs::same(function.file, current) || function.name_pos < 0 { continue; }
        outline_symbol(out, first, function.name, function.name_pos, 12);
        for parameter in function.arity {
            let index = function.parameter_base + parameter;
            outline_symbol(out, first, async_compiler::parameter_names[index], async_compiler::parameter_name_positions[index], 13, function.name);
        }
        outline_async_body(function.body, function.name, out, first);
    }
    for component, index in gs::components {
        if !gs::same(component.origin_file, current) { continue; }
        let locations = definition_json(index); if locations.len <= 2 { continue; }
        if !first { out.push(','); } first = false;
        out.append("{\"name\":"); json::format_string(out, gs::view(component.name));
        out.append(",\"kind\":12,\"location\":"); out.append(locations[1..locations.len - 1]); out.push('}');
        var prop = component.props.head;
        while prop >= 0 {
            let parameter = gs::nodes[gs::edges[prop].value];
            outline_symbol(out, first, parameter.text, parameter.pos, 13, component.name);
            prop = gs::edges[prop].next;
        }
        var declaration = component.declarations.head;
        while declaration >= 0 {
            let item = gs::declarations[gs::edges[declaration].value];
            if (item.kind == gs::INFERRED || item.kind == gs::CONSTANT || item.kind == gs::MEMO) && item.name_pos >= 0 {
                outline_symbol(out, first, item.name, item.name_pos, if item.kind == gs::CONSTANT { 14 } else { 13 }, component.name);
            }
            declaration = gs::edges[declaration].next;
        }
    }
    for record in gs::records {
        if !gs::same(record.origin_file, current) || record.name_pos < 0 { continue; }
        outline_symbol(out, first, record.name, record.name_pos, 23);
        var field = record.fields.head;
        while field >= 0 {
            let member = gs::nodes[gs::edges[field].value];
            outline_symbol(out, first, member.text, member.pos, 8, record.name);
            field = gs::edges[field].next;
        }
    }
    if async_profile_file(current) {
        for item in gs::imported_enums {
            if !gs::same(item.origin_file, current) { continue; }
            var valid = false; let position = document_byte(gs::source, item.origin_line, item.origin_character, valid);
            if valid { outline_symbol(out, first, item.name, position, 10); }
            var edge = item.members.head;
            while edge >= 0 {
                let member = gs::imported_members[gs::edges[edge].value]; let prefix = item.name.len + 1;
                if gs::same(member.origin_file, current) && member.name.len > prefix {
                    let label = gs::Text { start: member.name.start + prefix, len: member.name.len - prefix };
                    var member_valid = false; let member_position = document_byte(gs::source, member.origin_line, member.origin_character, member_valid);
                    if member_valid { outline_symbol(out, first, label, member_position, 22, item.name); }
                }
                edge = gs::edges[edge].next;
            }
        }
    }
    out.push(']'); return out;
}
fn outline_symbol(out: u8[>..]&, first: bool&, name: gs::Text, position: i64, kind: i64, container: gs::Text = gs::Text {}) {
    if position < 0 || position + name.len > gs::source.len || gs::source[position..position + name.len] != gs::view(name) { return; }
    if !first { out.push(','); } first = false;
    out.append("{\"name\":"); json::format_string(out, gs::view(name)); format(out, ",\"kind\":", kind);
    if container.len > 0 { out.append(",\"containerName\":"); json::format_string(out, gs::view(container)); }
    out.append(",\"location\":{\"uri\":"); let uri = file_uri(gs::filename); json::format_string(out, uri);
    out.append(",\"range\":"); out.append(completion_edit_range(gs::source, position, position + name.len)); out.append("}}");
}
// Completion is deliberately implemented in the compiler, rather than in the
// editor adapter.  The small tolerant scanner is useful while a document is
// incomplete (the normal analyzer quite correctly rejects incomplete GSX).
var completion_count: i64  = 0;
var completion_more:  bool = false;
fn completion_edit_range(source: const u8[:], start: i64, finish: i64) -> u8[>..] {
    var out: u8[>..] = [];
    if start < 0 || finish < start || finish > source.len { return out; }
    var line: i64 = 0; var line_start: i64 = 0; var at: i64 = 0;
    while at < start { if source[at] == '\n' { line++; line_start = at + 1; } at++; }
    var units: i64 = 0; at = line_start;
    while at < start {
        let c = source[at]; units += if c < 0x80 || c < 0xf0 { 1 } else { 2 };
        at += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
    }
    var end_line = line; var end_start = line_start; at = start;
    while at < finish { if source[at] == '\n' { end_line++; end_start = at + 1; } at++; }
    var end_units: i64 = 0; at = end_start;
    while at < finish {
        let c = source[at]; end_units += if c < 0x80 || c < 0xf0 { 1 } else { 2 };
        at += if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
    }
    format(out, "{\"start\":{\"line\":", line, ",\"character\":", units,
        "},\"end\":{\"line\":", end_line, ",\"character\":", end_units, "}}");
    return out;
}
fn completion_item(out: u8[>..]&, first: bool&, label: const u8[:], kind: i64, insert: const u8[:] = []) {
    if completion_count >= 64 { completion_more = true; return; } completion_count++;
    if !first { out.push(','); } first = false;
    out.append("{\"label\":"); json::format_string(out, label); format(out, ",\"kind\":", kind);
    let replacement = if insert.len > 0 { insert } else { label };
    if completion_edit_json.len > 0 {
        out.append(",\"textEdit\":{\"range\":"); out.append(completion_edit_json); out.append(",\"newText\":"); json::format_string(out, replacement); out.push('}');
    } else if insert.len > 0 { out.append(",\"insertText\":"); json::format_string(out, insert); }
    out.push('}');
}
fn completion_typed_item(out: u8[>..]&, first: bool&, label: const u8[:], detail: const u8[:]) {
    if completion_count >= 64 { completion_more = true; return; } completion_count++;
    if !first { out.push(','); } first = false;
    out.append("{\"label\":"); json::format_string(out, label); out.append(",\"kind\":10,\"detail\":"); json::format_string(out, detail);
    out.append(",\"documentation\":\"Required component parameter.\"");
    if completion_edit_json.len > 0 {
        out.append(",\"textEdit\":{\"range\":"); out.append(completion_edit_json); out.append(",\"newText\":"); json::format_string(out, label); out.push('}');
    }
    out.push('}');
}
fn completion_prefix_match(name: const u8[:], prefix: const u8[:]) -> bool {
    return prefix.len == 0 || (name.len >= prefix.len && name[..prefix.len] == prefix);
}
fn completion_edit_finish(source: const u8[:], ctx: const completion_context::Context) -> i64 {
    var finish = ctx.replace_end;
    if ctx.mode == completion_context::IMPORTED_MEMBER || ctx.mode == completion_context::IMPORTED_RECORD_FIELD || ctx.mode == completion_context::LOCAL_RECORD_FIELD || ctx.mode == completion_context::ENUM_MEMBER {
        while finish < source.len && completion_context::member_name_char(source[finish]) { finish++; }
        return finish;
    }
    // Only extend a non-empty lexical name whose start is immediately after a
    // tag opener or whitespace. This prevents completion from replacing text
    // inside quoted/interpolated attribute values.
    if ctx.prefix.len == 0 || ctx.replace_start <= 0 || ctx.replace_start > source.len ||
        !(source[ctx.replace_start - 1] == '<' || source[ctx.replace_start - 1] == '/' ||
          source[ctx.replace_start - 1] == ' ' || source[ctx.replace_start - 1] == '\t' ||
          source[ctx.replace_start - 1] == '\n' || source[ctx.replace_start - 1] == '\r') { return finish; }
    while finish < source.len && completion_context::name_char(source[finish]) { finish++; }
    return finish;
}
fn completion_intrinsic(tag: const u8[:]) -> bool {
    for name in ["section", "main", "div", "p", "span", "strong", "h1", "h2", "h3", "h4", "button", "label", "input", "textarea", "select", "option", "form", "fieldset", "legend", "output", "aside", "footer", "a", "header", "nav", "article", "pre", "code", "small", "em", "ul", "ol", "li", "table", "thead", "tbody", "tr", "th", "td", "caption", "iframe", "img", "progress", "h5", "h6", "details", "summary"] { if tag == name { return true; } }
    return false;
}
fn completion_builtin(tag: const u8[:]) -> bool {
    for name in ["Show", "For", "Loading", "Errored", "Reveal", "Title", "Meta"] { if name == tag { return true; } } return false;
}
fn completion_tags(out: u8[>..]&, first: bool&, prefix: const u8[:]) {
    for tag in ["section", "main", "div", "p", "span", "strong", "h1", "h2", "h3", "h4", "button", "label", "input", "textarea", "select", "option", "form", "fieldset", "legend", "output", "aside", "footer", "a", "header", "nav", "article", "pre", "code", "small", "em", "ul", "ol", "li", "table", "thead", "tbody", "tr", "th", "td", "caption", "iframe", "img", "progress", "h5", "h6", "details", "summary", "Show", "For", "Loading", "Errored", "Reveal", "Title", "Meta"] {
        if completion_prefix_match(tag, prefix) { completion_item(out, first, tag, 14, tag); }
    }
    // Only declarations from the real parser/import resolver become candidates.
    for component in gs::components { let name = gs::view(component.name); if !completion_builtin(name) && completion_prefix_match(name, prefix) { completion_item(out, first, name, 7, name); } }
}
fn completion_event(tag: const u8[:], event: const u8[:]) -> bool {
    if event == "onClick" { return true; }
    if event == "onSubmit" { return tag == "form"; }
    if event == "onInput" || event == "onKeyDown" { return tag == "input" || tag == "textarea"; }
    if event == "onChange" { return tag == "input" || tag == "select"; }
    return tag == "input" || tag == "textarea" || tag == "select" || tag == "button";
}
fn completion_attribute(tag: const u8[:], attr: const u8[:]) -> bool {
    if attr == "href" || attr == "rel" { return tag == "a"; }
    if attr == "src" || attr == "loading" { return tag == "img" || tag == "iframe"; }
    if attr == "alt" { return tag == "img"; }
    if attr == "type" { return tag == "input" || tag == "button"; }
    if attr == "value" { return tag == "input" || tag == "textarea" || tag == "select" || tag == "option" || tag == "progress" || tag == "button"; }
    if attr == "max" { return tag == "progress"; }
    if attr == "checked" { return tag == "input"; }
    if attr == "required" { return tag == "input" || tag == "textarea" || tag == "select"; }
    if attr == "disabled" { return tag == "input" || tag == "textarea" || tag == "select" || tag == "button" || tag == "fieldset" || tag == "option"; }
    return true;
}
fn completion_available(ctx: const completion_context::Context&, name: const u8[:]) -> bool {
    return completion_prefix_match(name, ctx.prefix) && !completion_context::has_attribute(ctx, name);
}
fn completion_attrs(out: u8[>..]&, first: bool&, ctx: const completion_context::Context&) {
    if completion_intrinsic(ctx.tag) {
        for attr in ["id", "class", "title", "type", "value", "name", "aria-label", "aria-pressed", "aria-current", "aria-hidden", "aria-live", "role", "tabindex", "href", "rel", "disabled", "required", "checked", "hidden", "max", "src", "loading", "alt", "data-fragment-url", "data-fragment-target", "data-example-player"] {
            if completion_available(ctx, attr) && completion_attribute(ctx.tag, attr) { completion_item(out, first, attr, 10, attr); }
        }
        for event in ["onClick", "onInput", "onChange", "onSubmit", "onKeyDown", "onFocus", "onBlur"] {
            if completion_available(ctx, event) && completion_event(ctx.tag, event) { completion_item(out, first, event, 10, event); }
        }
        return;
    }
    if completion_builtin(ctx.tag) {
        for attr in ["when", "keyed", "each", "fallback", "order", "collapsed", "name", "property", "content"] {
            let supported = (ctx.tag == "Show" && (attr == "when" || attr == "keyed")) || (ctx.tag == "For" && (attr == "each" || attr == "keyed")) || ((ctx.tag == "Loading" || ctx.tag == "Errored") && attr == "fallback") || (ctx.tag == "Reveal" && (attr == "order" || attr == "collapsed")) || (ctx.tag == "Meta" && (attr == "name" || attr == "property" || attr == "content"));
            if supported && completion_available(ctx, attr) { completion_item(out, first, attr, 10, attr); }
        }
        return;
    }
    for component in gs::components {
        if gs::view(component.name) != ctx.tag { continue; }
        var prop = component.props.head;
        while prop >= 0 {
            let node = gs::nodes[gs::edges[prop].value]; var name: u8[..256] = []; name.append(gs::view(node.text));
            if node.a != gs::CHILDREN_TYPE && completion_available(ctx, name) { let typ = gs::type_name(node.a as i32); completion_typed_item(out, first, name, gs::view(typ)); }
            prop = gs::edges[prop].next;
        }
        var callback = component.callbacks.head;
        while callback >= 0 {
            let node = gs::nodes[gs::edges[callback].value]; var name: u8[..256] = []; name.append(gs::view(node.text));
            if completion_available(ctx, name) { var detail: u8[>..] = []; detail.append("fn("); if node.b != gs::RESET_TYPE { let typ = gs::type_name(node.b as i32); detail.append(gs::view(typ)); } detail.push(')'); if node.c != gs::RESET_TYPE { detail.append(" -> "); let result = gs::type_name(node.c as i32); detail.append(gs::view(result)); } completion_typed_item(out, first, name, detail); }
            callback = gs::edges[callback].next;
        }
    }
}
fn completion_imported_item(out: u8[>..]&, first: bool&, label: const u8[:], detail: const u8[:], kind: i64 = 3) {
    if completion_count >= 64 { completion_more = true; return; } completion_count++;
    if !first { out.push(','); } first = false;
    out.append("{\"label\":"); json::format_string(out, label); format(out, ",\"kind\":", kind, ",\"detail\":"); json::format_string(out, detail);
    if completion_edit_json.len > 0 { out.append(",\"textEdit\":{\"range\":"); out.append(completion_edit_json); out.append(",\"newText\":"); json::format_string(out, label); out.push('}'); }
    out.push('}');
}
fn completion_imported_members(out: u8[>..]&, first: bool&, ctx: const completion_context::Context) {
    let alias = gs::store(ctx.tag);
    let server_input = language_server::profile_server.len > 0 && gs::filename == language_server::profile_server;
    for function, function_index in gs::imported_functions {
        if gs::async_server_function_start >= 0 && !server_input && function_index >= gs::async_server_function_start { continue; }
        if !gs::same(function.module, alias) || !completion_prefix_match(gs::view(function.name), ctx.prefix) { continue; }
        var detail: u8[>..] = []; detail.append("fn(");
        for parameter in function.arity { if parameter > 0 { detail.append(", "); } detail.append(imported_type_label(gs::imported_parameter_type(function, parameter))); }
        detail.append(") -> "); detail.append(imported_type_label(function.result));
        completion_imported_item(out, first, gs::view(function.name), detail);
    }
    let alias_prefix = gs::cat(alias, gs::store("::"));
    var records_allowed = false;
    for module, module_index in gs::imported_modules {
        if gs::same(module.alias, alias) { records_allowed = !(gs::async_server_module_start >= 0 && !server_input && module_index >= gs::async_server_module_start); }
    }
    if records_allowed {
        for record, record_index in gs::imported_records {
            let qualified = gs::view(record.name);
            if qualified.len <= alias_prefix.len || qualified[..alias_prefix.len] != gs::view(alias_prefix) { continue; }
            let short = qualified[alias_prefix.len..];
            if !completion_prefix_match(short, ctx.prefix) { continue; }
            let detail = imported_record_signature(record_index);
            let refreshed = gs::view(record.name); completion_imported_item(out, first, refreshed[alias_prefix.len..], detail, 22);
        }
        // Enum type names share the qualified imported-member context with
        // records. Offer only validated, visible, non-empty enums; variants
        // are completed after the caller types the following dot.
        for item, enum_index in gs::imported_enums {
            let qualified = gs::view(item.name);
            if qualified.len <= alias_prefix.len || qualified[..alias_prefix.len] != gs::view(alias_prefix) { continue; }
            if item.members.count == 0 || !imported_enum_visible(enum_index) { continue; }
            let short = qualified[alias_prefix.len..];
            if !completion_prefix_match(short, ctx.prefix) { continue; }
            var detail: u8[>..] = []; detail.append("enum "); detail.append(qualified);
            completion_imported_item(out, first, short, detail, 13);
        }
    }
}
fn completion_enum_members(out: u8[>..]&, first: bool&, ctx: const completion_context::Context) {
    let alias = gs::store(ctx.tag);
    let qualified = if alias.len > 0 { gs::cat(alias, gs::store("::"), gs::store(ctx.record)) } else { gs::store(ctx.record) };
    var found = -1;
    for item, index in gs::imported_enums { if gs::same(item.name, qualified) { found = index; break; } }
    if found < 0 || !imported_enum_visible(found) { return; }
    let declaration = gs::imported_enums[found]; let prefix = gs::cat(declaration.name, gs::store(".")); var edge = declaration.members.head;
    while edge >= 0 {
        let member = gs::imported_members[gs::edges[edge].value]; let full = gs::view(member.name);
        if full.len > prefix.len && full[..prefix.len] == gs::view(prefix) {
            let name = full[prefix.len..];
            if completion_prefix_match(name, ctx.prefix) { completion_imported_item(out, first, name, full, 20); }
        }
        edge = gs::edges[edge].next;
    }
}
fn completion_imported_record_fields(out: u8[>..]&, first: bool&, ctx: const completion_context::Context) {
    let alias = gs::store(ctx.tag); let qualified = gs::cat(alias, gs::store("::"), gs::store(ctx.record));
    let server_input = language_server::profile_server.len > 0 && gs::filename == language_server::profile_server;
    for record, record_index in gs::imported_records {
        if !gs::same(record.name, qualified) { continue; }
        if gs::async_server_module_start >= 0 && !server_input {
            for module, module_index in gs::imported_modules { if gs::same(module.alias, alias) && module_index >= gs::async_server_module_start { return; } }
        }
        if record.typ < gs::RECORD_BASE || record.typ >= gs::LIST_BASE { return; }
        var field = gs::records[record.typ - gs::RECORD_BASE].fields.head;
        while field >= 0 {
            let member = gs::nodes[gs::edges[field].value]; let name = member.text;
            if !completion_context::has_name(ctx, gs::view(name)) && completion_prefix_match(gs::view(name), ctx.prefix) {
                var detail: u8[>..] = []; detail.append(gs::view(record.name)); detail.push('.'); detail.append(gs::view(name)); detail.append(": "); detail.append(imported_type_label(member.a as i32));
                completion_imported_item(out, first, gs::view(name), detail, 5);
            }
            field = gs::edges[field].next;
        }
    }
}
fn completion_local_record_fields(out: u8[>..]&, first: bool&, ctx: const completion_context::Context) {
    let index = gs::record_index(gs::store(ctx.record));
    if index < 0 || index >= gs::records.len { return; }
    let typ = gs::RECORD_BASE + index;
    for imported in gs::imported_records { if imported.typ == typ { return; } }
    let record = gs::records[index]; var field = record.fields.head;
    while field >= 0 {
        let member = gs::nodes[gs::edges[field].value]; let name = member.text;
        if !completion_context::has_name(ctx, gs::view(name)) && completion_prefix_match(gs::view(name), ctx.prefix) {
            var detail: u8[>..] = []; detail.append(gs::view(record.name)); detail.push('.'); detail.append(gs::view(name)); detail.append(": "); detail.append(imported_type_label(member.a as i32));
            completion_imported_item(out, first, gs::view(name), detail, 5);
        }
        field = gs::edges[field].next;
    }
}
// A bare receiver shares the lexical shape of an enum name. Resolve only a
// declared prop of the original containing component; projected bodies cannot
// establish local variable types or callback scopes.
fn completion_record_prop_context(ctx: completion_context::Context&, source: const u8[:], cursor: i64) {
    if ctx.mode != completion_context::ENUM_MEMBER || ctx.tag.len > 0 { return; }
    if gs::imported_enum_type(gs::store(ctx.record)) >= 0 { return; }
    var function_name: u8[>..] = [];
    if !completion_projection::containing_function(source, cursor, function_name) { return; }
    let current_file = gs::store(gs::filename);
    for component in gs::components {
        if !gs::same(component.origin_file, current_file) || gs::view(component.name) != function_name { continue; }
        var edge = component.props.head;
        while edge >= 0 {
            let prop = gs::nodes[gs::edges[edge].value];
            if gs::view(prop.text) == ctx.record {
                let local, imported = record_type_origin(prop.a as i32);
                if local >= 0 {
                    let name = gs::records[local].name;
                    if name.len > 128 { return; }
                    ctx.record.clear(); ctx.record.append(gs::view(name)); ctx.mode = completion_context::LOCAL_RECORD_FIELD;
                } else if imported >= 0 {
                    let qualified = gs::view(gs::imported_records[imported].name); var split: i64 = 0;
                    while split + 1 < qualified.len && !(qualified[split] == ':' && qualified[split + 1] == ':') { split++; }
                    if split <= 0 || split + 2 >= qualified.len || split > 128 || qualified.len - split - 2 > 128 { return; }
                    ctx.tag.clear(); ctx.tag.append(qualified[..split]); ctx.record.clear(); ctx.record.append(qualified[split + 2..]);
                    ctx.mode = completion_context::IMPORTED_RECORD_FIELD;
                }
                return;
            }
            edge = gs::edges[edge].next;
        }
        return;
    }
}
fn completion_result(ctx: const completion_context::Context&) -> u8[>..] {
    completion_count = 0; completion_more = false;
    var out: u8[>..] = []; out.append("{\"items\":["); var first = true;
    if ctx.mode == completion_context::OPEN_TAG { completion_tags(out, first, ctx.prefix); }
    else if ctx.mode == completion_context::CLOSE_TAG {
        if ctx.fragment && ctx.prefix.len == 0 { completion_item(out, first, ">", 14, ">"); }
        else if ctx.top.len > 0 && completion_prefix_match(ctx.top, ctx.prefix) { completion_item(out, first, ctx.top, 14, ctx.top); }
    } else if ctx.mode == completion_context::ATTRIBUTE { completion_attrs(out, first, ctx); }
    else if ctx.mode == completion_context::IMPORTED_MEMBER { completion_imported_members(out, first, ctx); }
    else if ctx.mode == completion_context::IMPORTED_RECORD_FIELD { completion_imported_record_fields(out, first, ctx); }
    else if ctx.mode == completion_context::LOCAL_RECORD_FIELD { completion_local_record_fields(out, first, ctx); }
    else if ctx.mode == completion_context::ENUM_MEMBER { completion_enum_members(out, first, ctx); }
    out.append(if completion_more { "],\"isIncomplete\":true}" } else { "],\"isIncomplete\":false}" }); return out;
}
fn inspect_completion(source: const u8[:], cursor: i64) -> completion_context::Context {
    let imported = completion_context::imported_member(source, cursor);
    if imported.mode == completion_context::IMPORTED_MEMBER || imported.mode == completion_context::IMPORTED_RECORD_FIELD ||
        imported.mode == completion_context::LOCAL_RECORD_FIELD || imported.mode == completion_context::ENUM_MEMBER { return imported; }
    return completion_context::inspect(source, cursor);
}
fn tolerant_completion_json(index: i64, line_number: i64, character: i64) -> u8[>..] {
    let cursor = document_source_offset(index, line_number, character);
    if cursor < 0 { return "{\"items\":[],\"isIncomplete\":false}"; }
    let original = documents[index].body[..];
    var masked: u8[>..] = [];
    let lexical = if profile_colocated && completion_projection::mask_colocated_style(original, masked) { masked[..] } else { original };
    let ctx = inspect_completion(lexical, cursor);
    if ctx.mode == 0 { return "{\"isIncomplete\":false,\"items\":[]}"; }
    completion_edit_json.clear(); completion_edit_json.append(completion_edit_range(documents[index].body, ctx.replace_start, completion_edit_finish(documents[index].body, ctx)));
    return completion_result(ctx);
}
fn document_source_offset(index: i64, line_number: i64, character: i64) -> i64 {
    var line_start: i64 = 0; var line: i64 = 0; while line < line_number && line_start < documents[index].body.len { if documents[index].body[line_start] == '\n' { line++; } line_start++; }
    if line != line_number { return -1; } var line_end = line_start; while line_end < documents[index].body.len && documents[index].body[line_end] != '\n' { line_end++; }
    return line_start + cursor_byte(documents[index].body[line_start..line_end], character);
}
fn prepare_completion_projection(index: i64, line_number: i64, character: i64) -> bool {
    let cursor = document_source_offset(index, line_number, character); if cursor < 0 { return false; }
    let original = documents[index].body[..];
    var masked: u8[>..] = [];
    let lexical = if profile_colocated && completion_projection::mask_colocated_style(original, masked) { masked[..] } else { original };
    if inspect_completion(lexical, cursor).mode == 0 { return false; }
    // Async profile inputs are parsed by the async frontend, not the GSX
    // completion projection. Replacing their function body with markup would
    // create a false return-type error; keep the original valid body and let
    // the profile parser provide imported-function metadata.
    let profile_input = (profile_async && profile_functions.len == 0) || (profile_functions.len > 0 && documents[index].path == profile_functions) || (profile_server.len > 0 && documents[index].path == profile_server);
    if profile_input { completion_source.clear(); completion_projection_active = false; return true; }
    completion_source.clear(); completion_source.append(original); completion_projected_body.clear();
    if !completion_projection::project(lexical, completion_projected_body) { return false; }
    completion_projection_path.clear(); completion_projection_path.append(documents[index].path); completion_projection_active = true; return true;
}
fn tolerant_on_type_json(index: i64, line_number: i64, character: i64) -> u8[>..] {
    let cursor = document_source_offset(index, line_number, character); var out: u8[>..] = []; if cursor < 0 { out.append("[]"); return out; }
    let original = documents[index].body[..];
    var masked: u8[>..] = [];
    let lexical = if profile_colocated && completion_projection::mask_colocated_style(original, masked) { masked[..] } else { original };
    let context = completion_context::inspect(lexical, cursor); var close: u8[>..] = [];
    if completion_context::closing_text(context, lexical, cursor, close) { format(out, "[{\"range\":", point(line_number, character), ",\"newText\":"); json::format_string(out, close); out.append("}]"); } else { out.append("[]"); } return out;
}
fn query_source_offset() -> i64 {
    var source: u8[>..] = []; if completion_source.len > 0 { source.append(completion_source); } else { source.append(gs::source); } var current: i64 = 0; var start: i64 = 0;
    while current < query_line && start < source.len { if source[start] == '\n' { current++; } start++; }
    var finish = start; while finish < source.len && source[finish] != '\n' { finish++; }
    return start + cursor_byte(source[start..finish], query_character);
}
fn imported_call_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    for node in gs::nodes {
        if node.kind != gs::CALL || !gs::same(node.file, current_file) || node.pos < 0 { continue; }
        let imported = gs::imported_function_index(node.text);
        if imported >= 0 {
            let name_start = node.member_name_pos; let name_end = node.member_name_end;
            if name_start >= 0 && name_end >= name_start && source_offset >= name_start && source_offset < name_end { return imported; }
        }
    }
    return -1;
}
fn imported_record_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    for node in gs::nodes {
        if node.kind != gs::RECORD || !gs::same(node.file, current_file) || node.pos < 0 { continue; }
        if node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos { continue; }
        if source_offset < node.member_name_pos || source_offset >= node.member_name_end { continue; }
        for record, index in gs::imported_records {
            if record.typ >= gs::RECORD_BASE && record.typ < gs::LIST_BASE &&
                gs::same(gs::records[record.typ - gs::RECORD_BASE].name, node.text) { return index; }
        }
    }
    return -1;
}
fn imported_record_field_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64 {
    for node in gs::nodes {
        if node.kind != gs::RECORD || !gs::same(node.file, current_file) { continue; }
        var member_edge = node.list.head;
        while member_edge >= 0 {
            let member = gs::nodes[gs::edges[member_edge].value];
            if member.member_name_pos >= 0 && member.member_name_end > member.member_name_pos &&
                source_offset >= member.member_name_pos && source_offset < member.member_name_end {
                for record, index in gs::imported_records {
                    if record.typ < gs::RECORD_BASE || record.typ >= gs::LIST_BASE ||
                        !gs::same(gs::records[record.typ - gs::RECORD_BASE].name, node.text) { continue; }
                    var field_edge = gs::records[record.typ - gs::RECORD_BASE].fields.head; var ordinal: i64 = 0;
                    while field_edge >= 0 {
                        let field = gs::nodes[gs::edges[field_edge].value];
                        if gs::same(field.text, member.text) { return index, ordinal; }
                        ordinal++; field_edge = gs::edges[field_edge].next;
                    }
                }
            }
            member_edge = gs::edges[member_edge].next;
        }
    }
    return -1, -1;
}
fn imported_enum_member_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    if async_profile_file(current_file) {
        var line: i64 = 0; var character: i64 = 0;
        if reference_position(gs::source, source_offset, line, character) {
            for member, index in gs::imported_members { if gs::same(member.origin_file, current_file) && member.origin_line == line && character >= member.origin_character && character < member.origin_character + member.origin_name_units { return index; } }
        }
    }
    for node in gs::nodes {
        if node.kind != gs::MEMBER || !gs::same(node.file, current_file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos { continue; }
        if source_offset < node.member_name_pos || source_offset >= node.member_name_end || node.a < 0 || node.a >= gs::nodes.len { continue; }
        let base = gs::nodes[node.a]; if base.kind != gs::NAME { continue; }
        let index = gs::imported_member_index(gs::cat(base.text, gs::store("."), node.text));
        if index >= 0 { return index; }
    }
    return -1;
}
fn imported_enum_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    let component_type = component_annotation_type_at_offset(source_offset, current_file);
    if component_type >= gs::ENUM_BASE { return component_type - gs::ENUM_BASE; }
    let function_type = async_annotation_type_at_offset(source_offset, current_file);
    if function_type >= gs::ENUM_BASE { return function_type - gs::ENUM_BASE; }
    if async_profile_file(current_file) {
        var line: i64 = 0; var character: i64 = 0;
        if reference_position(gs::source, source_offset, line, character) {
            for item, index in gs::imported_enums { if gs::same(item.origin_file, current_file) && item.origin_line == line && character >= item.origin_character && character < item.origin_character + item.origin_name_units { return index; } }
        }
    }
    for node in gs::nodes {
        if node.kind != gs::MEMBER || !gs::same(node.file, current_file) || node.a < 0 || node.a >= gs::nodes.len { continue; }
        let base = gs::nodes[node.a];
        if base.kind != gs::NAME || base.member_name_pos < 0 || base.member_name_end <= base.member_name_pos { continue; }
        if source_offset < base.member_name_pos || source_offset >= base.member_name_end { continue; }
        if find(gs::view(base.text), "::") < 0 && !async_profile_file(current_file) { continue; }
        let typ = gs::imported_enum_type(base.text); if typ >= gs::ENUM_BASE { return typ - gs::ENUM_BASE; }
    }
    return -1;
}
fn imported_enum_visible(index: i64) -> bool {
    if index < 0 || index >= gs::imported_enums.len { return false; }
    if gs::async_server_module_start < 0 || (language_server::profile_server.len > 0 && gs::filename == language_server::profile_server) { return true; }
    let name = gs::view(gs::imported_enums[index].name); var split: i64 = -1; var i: i64 = 0;
    while i + 1 < name.len { if name[i] == ':' && name[i + 1] == ':' { split = i; break; } i++; }
    if split < 0 {
        let item = gs::imported_enums[index];
        return !item.server_only && item.origin_file.len > 0 && language_server::profile_functions.len > 0 && gs::same(item.origin_file, gs::store(language_server::profile_functions));
    }
    let alias = name[..split]; for module, module_index in gs::imported_modules { if gs::view(module.alias) == alias { return module_index < gs::async_server_module_start; } }
    return false;
}
fn imported_record_field_node(index: i64, ordinal: i64) -> i64 {
    if index < 0 || index >= gs::imported_records.len || ordinal < 0 { return -1; }
    let record = gs::imported_records[index];
    if record.typ < gs::RECORD_BASE || record.typ >= gs::LIST_BASE || ordinal >= record.field_count { return -1; }
    var edge = gs::records[record.typ - gs::RECORD_BASE].fields.head; var at: i64 = 0;
    while edge >= 0 { if at == ordinal { return gs::edges[edge].value; } at++; edge = gs::edges[edge].next; }
    return -1;
}
fn imported_type_label(typ: i32) -> u8[>..] {
    var out: u8[>..] = [];
    if typ >= gs::ENUM_BASE {
        for item in gs::imported_enums { if item.typ == typ { out.append(gs::view(item.name)); return out; } }
    }
    if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE {
        for item in gs::imported_records { if item.typ == typ { out.append(gs::view(item.name)); return out; } }
        out.append(gs::view(gs::records[typ - gs::RECORD_BASE].name)); return out;
    }
    out.append(gs::view(gs::type_name(typ))); return out;
}
fn imported_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_functions.len { return "null"; }
    let function = gs::imported_functions[index]; var signature: u8[>..] = [];
    signature.append(gs::view(function.module)); signature.append("::"); signature.append(gs::view(function.name)); signature.append("(");
    for parameter in function.arity { if parameter > 0 { signature.append(", "); } signature.append(imported_type_label(gs::imported_parameter_type(function, parameter))); }
    signature.append(") -> "); signature.append(imported_type_label(function.result));
    var contents: u8[>..] = []; contents.append("**"); contents.append(signature); contents.append("**");
    var out:      u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn imported_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_functions.len { return "[]"; }
    let function = gs::imported_functions[index];
    if function.origin_file.len == 0 || function.origin_line < 0 || function.origin_character < 0 { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(function.origin_file)); json::format_string(out, uri);
    format(out, ",\"range\":{\"start\":{\"line\":", function.origin_line, ",\"character\":", function.origin_character,
        "},\"end\":{\"line\":", function.origin_line, ",\"character\":", function.origin_character + function.origin_name_units, "}}}]"); return out;
}
fn imported_record_signature(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_records.len { return ""; }
    let record = gs::imported_records[index]; var out: u8[>..] = []; out.append("struct "); out.append(gs::view(record.name)); out.append(" { ");
    if record.typ >= gs::RECORD_BASE && record.typ < gs::LIST_BASE {
        var edge = gs::records[record.typ - gs::RECORD_BASE].fields.head; var first = true;
        while edge >= 0 { let field = gs::nodes[gs::edges[edge].value]; if !first { out.append(", "); } first = false; out.append(gs::view(field.text)); out.append(": "); out.append(imported_type_label(field.a as i32)); edge = gs::edges[edge].next; }
    }
    out.append(" }"); return out;
}
fn imported_record_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_records.len { return "null"; }
    var contents: u8[>..] = []; contents.append("**"); contents.append(imported_record_signature(index)); contents.append("**"); var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn imported_record_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_records.len { return "[]"; }
    let record = gs::imported_records[index];
    if record.origin_file.len == 0 || record.origin_line < 0 || record.origin_character < 0 { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(record.origin_file)); json::format_string(out, uri);
    format(out, ",\"range\":{\"start\":{\"line\":", record.origin_line, ",\"character\":", record.origin_character,
        "},\"end\":{\"line\":", record.origin_line, ",\"character\":", record.origin_character + record.origin_name_units, "}}}]"); return out;
}
fn imported_record_field_hover_json(index: i64, ordinal: i64) -> u8[>..] {
    let field_node = imported_record_field_node(index, ordinal); if field_node < 0 { return "null"; }
    let record = gs::imported_records[index]; let field = gs::nodes[field_node];
    var contents: u8[>..] = []; format(contents, "**field ", gs::view(record.name), ".", gs::view(field.text), ": "); contents.append(imported_type_label(field.a as i32)); contents.append("**");
    var out:      u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn imported_record_field_definition_json(index: i64, ordinal: i64) -> u8[>..] {
    let field_node = imported_record_field_node(index, ordinal); if field_node < 0 { return "[]"; }
    let record = gs::imported_records[index]; let origin_index = record.field_base + ordinal;
    if record.origin_file.len == 0 || record.field_base < 0 || origin_index < 0 || origin_index >= gs::imported_record_field_origins.len { return "[]"; }
    let origin = gs::imported_record_field_origins[origin_index]; if origin.line < 0 || origin.character < 0 { return "[]"; }
    let units = gs::imported_utf16_units(gs::view(gs::nodes[field_node].text));
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(record.origin_file)); json::format_string(out, uri);
    format(out, ",\"range\":{\"start\":{\"line\":", origin.line, ",\"character\":", origin.character,
        "},\"end\":{\"line\":", origin.line, ",\"character\":", origin.character + units, "}}}]"); return out;
}
fn local_record_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    for record, index in gs::records {
        if !gs::same(record.origin_file, current_file) || record.name_pos < 0 { continue; }
        let finish = record.name_pos + record.name.len;
        if source_offset >= record.name_pos && source_offset < finish && finish <= gs::source.len && gs::source[record.name_pos..finish] == gs::view(record.name) { return index; }
    }
    for node in gs::nodes {
        if node.kind != gs::RECORD || !gs::same(node.file, current_file) || node.pos < 0 { continue; }
        let index = gs::record_index(node.text); if index < 0 || index >= gs::records.len { continue; }
        let record = gs::records[index]; if record.origin_file.len == 0 || record.name_pos < 0 { continue; }
        if source_offset >= node.pos && source_offset < node.pos + node.text.len && node.pos + node.text.len <= gs::source.len && gs::source[node.pos..node.pos + node.text.len] == gs::view(node.text) { return index; }
    }
    return -1;
}
fn component_annotation_type_at_offset(source_offset: i64, current_file: gs::Text) -> i32 {
    for component in gs::components {
        if !gs::same(component.origin_file, current_file) { continue; }
        var edge = component.props.head;
        while edge >= 0 {
            let prop = gs::nodes[gs::edges[edge].value];
            if prop.type_name_pos >= 0 && source_offset >= prop.type_name_pos && source_offset < prop.type_name_end { return prop.a as i32; }
            edge = gs::edges[edge].next;
        }
    }
    return -1;
}
fn typed_record_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64 {
    let component_type = component_annotation_type_at_offset(source_offset, current_file);
    if component_type >= 0 { return record_type_origin(component_type); }
    for node in gs::nodes {
        if node.kind != gs::TYPED || !gs::same(node.file, current_file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos { continue; }
        if source_offset < node.member_name_pos || source_offset >= node.member_name_end { continue; }
        let local = gs::record_index(node.aux);
        if local >= 0 && gs::records[local].origin_file.len > 0 { return local, -1; }
        let typ = gs::imported_record_type(node.aux);
        if typ >= 0 { for record, index in gs::imported_records { if record.typ == typ { return -1, index; } } }
    }
    return -1, -1;
}
fn record_type_origin(typ: i32) -> i64, i64 {
    if typ < gs::RECORD_BASE || typ >= gs::LIST_BASE { return -1, -1; }
    let local = typ - gs::RECORD_BASE;
    if local >= 0 && local < gs::records.len && gs::records[local].origin_file.len > 0 { return local, -1; }
    for record, index in gs::imported_records { if record.typ == typ { return -1, index; } }
    return -1, -1;
}
fn async_annotation_type_at_offset(source_offset: i64, current_file: gs::Text) -> i32 {
    if !async_profile_file(current_file) { return -1; }
    for node in gs::nodes {
        if node.kind != async_compiler::LET || !gs::same(node.file, current_file) || node.type_name_pos < 0 || node.type_name_end <= node.type_name_pos { continue; }
        if source_offset >= node.type_name_pos && source_offset < node.type_name_end { return node.c as i32; }
    }
    for function in async_compiler::functions {
        if !gs::same(function.file, current_file) { continue; }
        for parameter in function.arity {
            let start = async_compiler::parameter_type_pos(function, parameter); let finish = async_compiler::parameter_type_end(function, parameter);
            if start >= 0 && source_offset >= start && source_offset < finish { return async_compiler::parameter_type(function, parameter); }
        }
        if function.result_type_pos >= 0 && source_offset >= function.result_type_pos && source_offset < function.result_type_end { return function.result_type; }
    }
    return -1;
}
fn typed_async_record_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64 {
    return record_type_origin(async_annotation_type_at_offset(source_offset, current_file));
}
fn local_record_field_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64 {
    for record, index in gs::records {
        if !gs::same(record.origin_file, current_file) { continue; }
        var edge = record.fields.head; var ordinal: i64 = 0;
        while edge >= 0 {
            let field = gs::nodes[gs::edges[edge].value]; let finish = field.pos + field.text.len;
            if field.pos >= 0 && source_offset >= field.pos && source_offset < finish && finish <= gs::source.len && gs::source[field.pos..finish] == gs::view(field.text) { return index, ordinal; }
            ordinal++; edge = gs::edges[edge].next;
        }
    }
    for node in gs::nodes {
        if node.kind != gs::RECORD || !gs::same(node.file, current_file) { continue; }
        let index = gs::record_index(node.text); if index < 0 || index >= gs::records.len { continue; }
        let record = gs::records[index]; if record.origin_file.len == 0 { continue; }
        var edge = node.list.head;
        while edge >= 0 { let attr = gs::nodes[gs::edges[edge].value]; if attr.kind == gs::ATTR && attr.member_name_pos >= 0 && attr.member_name_end > attr.member_name_pos && source_offset >= attr.member_name_pos && source_offset < attr.member_name_end {
            var field_edge = record.fields.head; var field_ordinal: i64 = 0;
            while field_edge >= 0 { let field = gs::nodes[gs::edges[field_edge].value]; if gs::same(field.text, attr.text) { return index, field_ordinal; } field_ordinal++; field_edge = gs::edges[field_edge].next; }
        } edge = gs::edges[edge].next; }
    }
    return -1, -1;
}
fn typed_record_member_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64 {
    for node in gs::nodes {
        if node.kind != gs::MEMBER || !gs::same(node.file, current_file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos || node.resolved_member < 0 || node.resolved_member >= gs::nodes.len { continue; }
        if source_offset < node.member_name_pos || source_offset >= node.member_name_end { continue; }
        for record, index in gs::records {
            var edge = record.fields.head; var ordinal: i64 = 0;
            while edge >= 0 { if gs::edges[edge].value == node.resolved_member { return index, ordinal; } ordinal++; edge = gs::edges[edge].next; }
        }
    }
    return -1, -1;
}
fn typed_record_receiver_hover(source_offset: i64, current_file: gs::Text) -> u8[>..] {
    var owner: i64 = -1; var name = gs::Text {};
    for node in gs::nodes {
        if node.kind != gs::MEMBER || !gs::same(node.file, current_file) || node.resolved_member < 0 || node.a < 0 || node.a >= gs::nodes.len { continue; }
        let base = gs::nodes[node.a]; let finish = base.pos + base.text.len;
        if base.kind != gs::NAME || !gs::same(base.file, current_file) || base.pos < 0 || source_offset < base.pos || source_offset >= finish || finish > gs::source.len || gs::source[base.pos..finish] != gs::view(base.text) { continue; }
        for record, index in gs::records {
            var field = record.fields.head;
            while field >= 0 {
                if gs::edges[field].value == node.resolved_member {
                    // A projected/copied source token must have one nominal owner.
                    if owner >= 0 && owner != index { return "null"; }
                    owner = index; name = base.text; break;
                }
                field = gs::edges[field].next;
            }
        }
    }
    if owner < 0 { return "null"; }
    return declared_value_hover_json("value", name, (gs::RECORD_BASE + owner) as i32);
}
fn local_record_signature(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::records.len { return ""; }
    let record = gs::records[index]; var out: u8[>..] = []; out.append("struct "); out.append(gs::view(record.name)); out.append(" { "); var edge = record.fields.head; var first = true;
    while edge >= 0 { let field = gs::nodes[gs::edges[edge].value]; if !first { out.append(", "); } first = false; out.append(gs::view(field.text)); out.append(": "); out.append(imported_type_label(field.a as i32)); edge = gs::edges[edge].next; }
    out.append(" }"); return out;
}
fn local_record_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::records.len { return "null"; }
    var contents: u8[>..] = []; contents.append("**"); contents.append(local_record_signature(index)); contents.append("**"); var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn local_record_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::records.len { return "[]"; }
    let record = gs::records[index]; if record.origin_file.len == 0 || record.name_pos < 0 { return "[]"; }
    let field_node = local_record_field_node(index, 0); var source: u8[>..] = [];
    if gs::same(record.origin_file, gs::store(gs::filename)) { source.append(gs::source); } else if field_node >= 0 { source.append(gs::view(gs::nodes[field_node].source_text)); }
    if record.name_pos + record.name.len > source.len { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(record.origin_file)); json::format_string(out, uri); out.append(",\"range\":"); out.append(completion_edit_range(source, record.name_pos, record.name_pos + record.name.len)); out.append("}]"); return out;
}
fn local_record_field_node(index: i64, ordinal: i64) -> i64 {
    if index < 0 || index >= gs::records.len || ordinal < 0 { return -1; }
    var edge = gs::records[index].fields.head; var at: i64 = 0; while edge >= 0 { if at == ordinal { return gs::edges[edge].value; } at++; edge = gs::edges[edge].next; } return -1;
}
fn local_record_field_hover_json(index: i64, ordinal: i64) -> u8[>..] {
    let field_node = local_record_field_node(index, ordinal); if field_node < 0 { return "null"; }
    let record = gs::records[index]; let field = gs::nodes[field_node]; var contents: u8[>..] = []; format(contents, "**field ", gs::view(record.name), ".", gs::view(field.text), ": "); contents.append(imported_type_label(field.a as i32)); contents.append("**"); var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn local_record_field_definition_json(index: i64, ordinal: i64) -> u8[>..] {
    let field_node = local_record_field_node(index, ordinal); if field_node < 0 { return "[]"; }
    let record = gs::records[index]; let field = gs::nodes[field_node]; if record.origin_file.len == 0 || field.pos < 0 { return "[]"; }
    var source: u8[>..] = []; if gs::same(record.origin_file, gs::store(gs::filename)) { source.append(gs::source); } else { source.append(gs::view(field.source_text)); }
    if field.pos + field.text.len > source.len { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(record.origin_file)); json::format_string(out, uri); out.append(",\"range\":"); out.append(completion_edit_range(source, field.pos, field.pos + field.text.len)); out.append("}]"); return out;
}
fn imported_enum_member_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_members.len { return "null"; }
    let member = gs::imported_members[index]; var text: u8[>..] = []; text.append("**enum member "); text.append(gs::view(member.name)); text.append("**"); var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, text); out.append("}}"); return out;
}
fn imported_enum_member_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_members.len { return "[]"; }
    let member = gs::imported_members[index]; if member.origin_file.len == 0 || member.origin_line < 0 || member.origin_character < 0 { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(member.origin_file)); json::format_string(out, uri);
    format(out, ",\"range\":{\"start\":{\"line\":", member.origin_line, ",\"character\":", member.origin_character, "},\"end\":{\"line\":", member.origin_line, ",\"character\":", member.origin_character + member.origin_name_units, "}}}]"); return out;
}
fn imported_enum_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_enums.len { return "null"; }
    let item = gs::imported_enums[index]; var text: u8[>..] = []; text.append("**enum "); text.append(gs::view(item.name)); text.append("**"); var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, text); out.append("}}"); return out;
}
fn imported_enum_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_enums.len { return "[]"; }
    let item = gs::imported_enums[index]; if item.origin_file.len == 0 || item.origin_line < 0 || item.origin_character < 0 { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(item.origin_file)); json::format_string(out, uri);
    format(out, ",\"range\":{\"start\":{\"line\":", item.origin_line, ",\"character\":", item.origin_character, "},\"end\":{\"line\":", item.origin_line, ",\"character\":", item.origin_character + item.origin_name_units, "}}}]"); return out;
}
fn reference_position(source: const u8[:], offset: i64, line: i64&, character: i64&) -> bool {
    if offset < 0 || offset > source.len || !text::valid_utf8(source) { return false; }
    line = 0; character = 0; var at: i64 = 0;
    while at < offset {
        let c = source[at];
        if c == 13 { line++; character = 0; at++; if at < offset && source[at] == 10 { at++; } continue; }
        if c == 10 { line++; character = 0; at++; continue; }
        let width = if c < 0x80 { 1 } else if c < 0xe0 { 2 } else if c < 0xf0 { 3 } else { 4 };
        if at + width > offset { return false; }
        character += if width == 4 { 2 } else { 1 }; at += width;
    }
    return true;
}
fn reference_seen(seen: const u8[:], key: const u8[:]) -> bool {
    var at: i64 = 0;
    while at < seen.len {
        let begin = at; while at < seen.len && seen[at] != 10 { at++; }
        if at - begin == key.len {
            var same = true; for c, i in key { if seen[begin + i] != c { same = false; } }
            if same { return true; }
        }
        if at < seen.len { at++; }
    }
    return false;
}
fn append_reference(out: u8[>..]&, seen: u8[>..]&, first: bool&, count: i64&, file: const u8[:], source: const u8[:], start: i64, finish: i64, expected: const u8[:]) -> bool {
    if start < 0 || finish < start || finish > source.len || finish - start != expected.len || source[start..finish] != expected { return true; }
    var start_line: i64 = 0; var start_character: i64 = 0; var end_line: i64 = 0; var end_character: i64 = 0;
    if !reference_position(source, start, start_line, start_character) || !reference_position(source, finish, end_line, end_character) { return true; }
    var key: u8[>..] = []; let key_uri = file_uri(file); key.append(key_uri); key.push(':'); format(key, start, ":", finish);
    if reference_seen(seen, key) { return true; }
    if count >= 512 { return false; }
    var candidate: u8[>..] = []; candidate.append("{\"uri\":"); let uri = file_uri(file); json::format_string(candidate, uri);
    format(candidate, ",\"range\":{\"start\":{\"line\":", start_line, ",\"character\":", start_character,
        "},\"end\":{\"line\":", end_line, ",\"character\":", end_character, "}}}");
    if out.len + candidate.len + 3 > 65536 { return false; }
    if !first { out.push(','); } first = false; out.append(candidate); seen.append(key); seen.push(10); count++; return true;
}
fn references_json_for_component(index: i64) -> u8[>..] {
    var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0;
    if index < 0 || index >= gs::components.len { return "[]"; }
    let component = gs::components[index]; let name = gs::view(component.name);
    if query_include_declaration && component.origin_file.len > 0 && component.name_pos >= 0 {
        var source: u8[>..] = []; if gs::same(component.origin_file, gs::store(gs::filename)) { source.append(gs::source); } else if component.tree >= 0 { source.append(gs::view(gs::nodes[component.tree].source_text)); }
        if !append_reference(out, seen, first, count, gs::view(component.origin_file), source, component.name_pos, component.name_pos + name.len, name) { return "{\"referenceLimit\":true}"; }
    }
    for node in gs::nodes {
        if node.kind != gs::ELEMENT || !gs::same(node.text, component.name) || node.file.len == 0 || node.pos < 0 { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.pos, node.pos + name.len, name) { return "{\"referenceLimit\":true}"; }
        if node.member_name_pos >= 0 && node.member_name_end > node.member_name_pos {
            if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.member_name_pos, node.member_name_end, name) { return "{\"referenceLimit\":true}"; }
        }
    }
    var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
fn references_json_for_imported(index: i64) -> u8[>..] {
    var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0;
    if index < 0 || index >= gs::imported_functions.len { return "[]"; }
    let function = gs::imported_functions[index]; let name = gs::view(function.name);
    if query_include_declaration && function.origin_file.len > 0 && function.origin_line >= 0 && function.origin_character >= 0 {
        var declaration: u8[>..] = []; declaration.append("{\"uri\":"); let uri = file_uri(gs::view(function.origin_file)); json::format_string(declaration, uri);
        format(declaration, ",\"range\":{\"start\":{\"line\":", function.origin_line, ",\"character\":", function.origin_character,
            "},\"end\":{\"line\":", function.origin_line, ",\"character\":", function.origin_character + function.origin_name_units, "}}}");
        let declaration_key = str(file_uri(gs::view(function.origin_file)), ":", function.origin_line, ":", function.origin_character, ":", function.origin_name_units);
        if !reference_seen(seen, declaration_key) {
            if count >= 512 || declaration.len + out.len + 3 > 65536 { return "{\"referenceLimit\":true}"; }
            if !first { out.push(','); } first = false; out.append(declaration); count++; seen.append(declaration_key); seen.push(10);
        }
    }
    for node in gs::nodes {
        if node.kind != gs::CALL || node.member_name_pos < 0 || node.member_name_end < node.member_name_pos || gs::imported_function_index(node.text) != index { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.member_name_pos, node.member_name_end, name) { return "{\"referenceLimit\":true}"; }
    }
    var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
fn references_json_for_enum_member(index: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_members.len { return "[]"; }
    let member = gs::imported_members[index]; let enum_index = member.typ - gs::ENUM_BASE;
    if !imported_enum_visible(enum_index) || member.origin_file.len == 0 { return "[]"; }
    let full = gs::view(member.name); var dot: i64 = full.len; while dot > 0 && full[dot - 1] != '.' { dot--; }
    if dot >= full.len { return "[]"; }
    let name = gs::Text { start: member.name.start + dot, len: member.name.len - dot }; var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0;
    if query_include_declaration && member.origin_line >= 0 && member.origin_character >= 0 && member.origin_name_units > 0 {
        var declaration: u8[>..] = []; declaration.append("{\"uri\":"); let uri = file_uri(gs::view(member.origin_file)); json::format_string(declaration, uri);
        format(declaration, ",\"range\":{\"start\":{\"line\":", member.origin_line, ",\"character\":", member.origin_character, "},\"end\":{\"line\":", member.origin_line, ",\"character\":", member.origin_character + member.origin_name_units, "}}}");
        let declaration_key = str(uri, ":", member.origin_line, ":", member.origin_character, ":", member.origin_name_units);
        if !reference_seen(seen, declaration_key) {
            if count >= 512 || declaration.len + out.len + 3 > 65536 { return "{\"referenceLimit\":true}"; }
            if !first { out.push(','); } first = false; out.append(declaration); count++; seen.append(declaration_key); seen.push(10);
        }
    }
    for node in gs::nodes {
        if node.kind != gs::MEMBER || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos || node.a < 0 || node.a >= gs::nodes.len { continue; }
        let base = gs::nodes[node.a]; if base.kind != gs::NAME { continue; }
        if gs::imported_member_index(gs::cat(base.text, gs::store("."), node.text)) != index { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.member_name_pos, node.member_name_end, gs::view(name)) { return "{\"referenceLimit\":true}"; }
    }
    var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
// First field-reference slice: accepted member reads in the current document.
// A resolved declaration ID, never a matching field spelling, owns each use.
fn references_json_for_record_field(record_index: i64, ordinal: i64, current_file: gs::Text) -> u8[>..] {
    let field_id = local_record_field_node(record_index, ordinal); if field_id < 0 { return "[]"; }
    let name = gs::nodes[field_id].text;
    var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0;
    if query_include_declaration {
        let local, imported = record_type_origin((gs::RECORD_BASE + record_index) as i32);
        let declaration = if imported >= 0 { imported_record_field_definition_json(imported, ordinal) } else if local >= 0 { local_record_field_definition_json(local, ordinal) } else { str("[]") };
        if declaration.len > 2 {
            if declaration.len > 65536 { return "{\"referenceLimit\":true}"; }
            // Declarations aren't MEMBER nodes; use deduplication below cannot repeat it.
            out.append(declaration[1..declaration.len - 1]); first = false; count = 1;
        }
    }
    for node in gs::nodes {
        if node.kind != gs::MEMBER || !gs::same(node.file, current_file) || node.resolved_member != field_id { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.member_name_pos, node.member_name_end, gs::view(name)) { return "{\"referenceLimit\":true}"; }
    }
    var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
fn signature_call_at_offset(source_offset: i64, current_file: gs::Text) -> i64, i64, bool {
    var found: i64 = -1; var active: i64 = 0; var local = false; var best_start: i64 = -1;
    for node in gs::nodes {
        if node.kind != gs::CALL || !gs::same(node.file, current_file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos { continue; }
        let function = gs::imported_function_index(node.text); var local_function: i64 = -1;
        if function < 0 {
            if !async_profile_file(current_file) { continue; }
            local_function = async_compiler::find(node.text);
            if local_function < 0 || !gs::same(async_compiler::functions[local_function].file, current_file) { continue; }
        }
        let source = gs::view(node.source_text); var open = node.member_name_end;
        loop {
            while open < source.len && gs::is_space(source[open]) { open++; }
            if open + 1 < source.len && source[open] == '/' && source[open + 1] == '/' { while open < source.len && source[open] != '\n' { open++; } continue; }
            if open + 1 < source.len && source[open] == '/' && source[open + 1] == '*' {
                let end = completion_projection::block_comment_end(source, open);
                if end < 0 { open = source.len; break; } open = end; continue;
            }
            break;
        }
        if open >= source.len || source[open] != '(' { continue; }
        var depth: i64 = 1; var braces: i64 = 0; var brackets: i64 = 0; var commas: i64 = 0; var quote: u8 = 0; var line_comment = false; var i = open + 1; var close = -1;
        while i < source.len {
            if line_comment { if source[i] == '\n' { line_comment = false; } i++; continue; }
            if quote != 0 { if source[i] == '\\' { i += 2; continue; } if source[i] == quote { quote = 0; } i++; continue; }
            if source[i] == '"' || source[i] == '\'' { quote = source[i]; i++; continue; }
            if i + 1 < source.len && source[i] == '/' && source[i + 1] == '/' { line_comment = true; i += 2; continue; }
            if i + 1 < source.len && source[i] == '/' && source[i + 1] == '*' { let end = completion_projection::block_comment_end(source, i); if end < 0 { break; } i = end; continue; }
            if source[i] == '(' { depth++; }
            else if source[i] == ')' { depth--; if depth == 0 { close = i; break; } }
            else if source[i] == '{' { braces++; }
            else if source[i] == '}' && braces > 0 { braces--; }
            else if source[i] == '[' { brackets++; }
            else if source[i] == ']' && brackets > 0 { brackets--; }
            else if source[i] == ',' && depth == 1 && braces == 0 && brackets == 0 && source_offset > i { commas++; }
            i++;
        }
        if close >= 0 && source_offset > open && source_offset <= close && (best_start < 0 || node.pos >= best_start) {
            if function >= 0 { found = function; local = false; }
            else { found = local_function; local = true; }
            active = commas; best_start = node.pos;
        }
    }
    return found, active, local;
}
fn signature_help_json(index: i64, var active: i64) -> u8[>..] {
    if index < 0 || index >= gs::imported_functions.len { return "null"; }
    if gs::async_server_function_start >= 0 && !(language_server::profile_server.len > 0 && gs::filename == language_server::profile_server) && index >= gs::async_server_function_start { return "null"; }
    let function = gs::imported_functions[index]; if active >= function.arity { active = function.arity - 1; } if active < 0 { active = 0; }
    var label: u8[>..] = []; var parameter_start: i64[>..] = []; var parameter_end: i64[>..] = [];
    label.append(gs::view(function.module)); label.append("::"); label.append(gs::view(function.name)); label.append("(");
    for parameter in function.arity {
        if parameter > 0 { label.append(", "); }
        parameter_start.push(gs::imported_utf16_units(label));
        label.append(imported_type_label(gs::imported_parameter_type(function, parameter)));
        parameter_end.push(gs::imported_utf16_units(label));
    }
    label.append(") -> "); label.append(imported_type_label(function.result));
    var out: u8[>..] = []; out.append("{\"signatures\":[{\"label\":"); json::format_string(out, label); out.append(",\"parameters\":[");
    for parameter in function.arity { if parameter > 0 { out.push(','); } format(out, "{\"label\":[", parameter_start[parameter], ",", parameter_end[parameter], "]}"); }
    out.append("]"); if function.arity > 0 { format(out, ",\"activeParameter\":", active); }
    out.append("}],\"activeSignature\":0"); if function.arity > 0 { format(out, ",\"activeParameter\":", active); } out.push('}'); return out;
}
fn async_signature_help_json(index: i64, var active: i64) -> u8[>..] {
    if index < 0 || index >= async_compiler::functions.len { return "null"; }
    let function = async_compiler::functions[index]; if active >= function.public_arity { active = function.public_arity - 1; } if active < 0 { active = 0; }
    var label: u8[>..] = []; var parameter_start: i64[>..] = []; var parameter_end: i64[>..] = [];
    label.append(gs::view(function.name)); label.append("(");
    for parameter in function.public_arity {
        if parameter > 0 { label.append(", "); }
        let actual = async_compiler::parameter_index(function, parameter);
        parameter_start.push(gs::imported_utf16_units(label)); label.append(gs::view(async_compiler::parameter_name(function, actual))); label.append(": "); label.append(gs::view(async_compiler::source_type_name(async_compiler::parameter_type(function, actual)))); parameter_end.push(gs::imported_utf16_units(label));
    }
    label.append(") -> "); label.append(gs::view(async_compiler::source_type_name(function.result_type)));
    var out: u8[>..] = []; out.append("{\"signatures\":[{\"label\":"); json::format_string(out, label); out.append(",\"parameters\":[");
    for parameter in function.public_arity { if parameter > 0 { out.push(','); } format(out, "{\"label\":[", parameter_start[parameter], ",", parameter_end[parameter], "]}"); }
    out.append("]"); if function.public_arity > 0 { format(out, ",\"activeParameter\":", active); }
    out.append("}],\"activeSignature\":0"); if function.public_arity > 0 { format(out, ",\"activeParameter\":", active); } out.push('}'); return out;
}
fn async_profile_file(file: gs::Text) -> bool {
    if !profile_async && !profile_async_view && !profile_actions { return false; }
    if profile_async && profile_functions.len == 0 { return true; }
    if profile_functions.len > 0 && gs::same(file, gs::store(profile_functions)) { return true; }
    if profile_server.len > 0 && gs::same(file, gs::store(profile_server)) { return true; }
    return false;
}
fn declared_value_hover_json(role: const u8[:], name: gs::Text, typ: i32) -> u8[>..] {
    let type_label = async_compiler::source_type_name(typ);
    var contents: u8[>..] = []; format(contents, "**", role, " ", gs::view(name), ": ", gs::view(type_label), "**");
    var out:      u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn component_parameter_hover(source_offset: i64, current_file: gs::Text) -> u8[>..] {
    for component in gs::components {
        if !gs::same(component.origin_file, current_file) { continue; }
        var edge = component.props.head;
        while edge >= 0 {
            let prop = gs::nodes[gs::edges[edge].value]; let finish = prop.pos + prop.text.len;
            if prop.pos >= 0 && source_offset >= prop.pos && source_offset < finish && finish <= gs::source.len && gs::source[prop.pos..finish] == gs::view(prop.text) {
                return declared_value_hover_json("parameter", gs::cat(component.name, gs::store("."), prop.text), prop.a as i32);
            }
            edge = gs::edges[edge].next;
        }
    }
    return "null";
}
fn async_declared_value_hover(source_offset: i64, current_file: gs::Text) -> u8[>..] {
    if !async_profile_file(current_file) { return "null"; }
    for function in async_compiler::functions {
        if !gs::same(function.file, current_file) { continue; }
        for parameter in function.arity {
            let index = function.parameter_base + parameter; let position = async_compiler::parameter_name_positions[index]; let name = async_compiler::parameter_names[index];
            if position >= 0 && source_offset >= position && source_offset < position + name.len && position + name.len <= gs::source.len && gs::source[position..position + name.len] == gs::view(name) {
                let qualified = gs::cat(function.name, gs::store("."), name);
                return declared_value_hover_json("parameter", qualified, async_compiler::parameter_type(function, parameter));
            }
        }
    }
    for node in gs::nodes {
        if node.kind != async_compiler::LET || node.c < 0 || !gs::same(node.file, current_file) || node.member_name_pos < 0 { continue; }
        let finish = node.member_name_pos + node.text.len;
        if source_offset >= node.member_name_pos && source_offset < finish && finish <= gs::source.len && gs::source[node.member_name_pos..finish] == gs::view(node.text) { return declared_value_hover_json(if node.b == 1 { "var" } else { "let" }, node.text, node.c as i32); }
    }
    return "null";
}
// Resolve the compiler's actual lexical binding metadata. Declaration tokens
// use Decl.name_pos; reads use the Node link written by lower_expression.
fn scalar_binding_declaration(index: i64) -> bool {
    if index < 0 || index >= gs::declarations.len { return false; }
    let typ = gs::declarations[index].resolved_type;
    return typ == gs::INT_TYPE || typ == gs::BOOL_TYPE || typ == gs::STRING_TYPE || typ == gs::OWNED_TEXT_TYPE;
}
fn local_binding_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    for node in gs::nodes {
        if (node.kind == gs::NAME || (node.kind == gs::ACTION && !node.flag)) && scalar_binding_declaration(node.resolved_declaration) && gs::same(node.file, current_file) && node.pos >= 0 {
            let finish = node.pos + node.text.len;
            if source_offset >= node.pos && source_offset < finish && finish <= gs::source.len && gs::source[node.pos..finish] == gs::view(node.text) { return node.resolved_declaration; }
        }
    }
    for component in gs::components {
        if !gs::same(component.origin_file, current_file) { continue; }
        var edge = component.declarations.head;
        while edge >= 0 {
            let declaration_index = gs::edges[edge].value; let declaration = gs::declarations[declaration_index];
            if scalar_binding_declaration(declaration_index) && (declaration.kind == gs::SIGNAL || declaration.kind == gs::INFERRED || declaration.kind == gs::MEMO || declaration.kind == gs::CONSTANT) && declaration.name_pos >= 0 {
                let finish = declaration.name_pos + declaration.name.len;
                if source_offset >= declaration.name_pos && source_offset < finish && finish <= gs::source.len && gs::source[declaration.name_pos..finish] == gs::view(declaration.name) { return declaration_index; }
            }
            edge = gs::edges[edge].next;
        }
    }
    return -1;
}
// Context reads carry the actual consumer `from (...)` node through lowering.
// Keep this separate from ordinary declaration IDs: a context requirement is
// not a signal/let declaration and must never resolve to the provider prop.
fn context_name_at(node: const gs::Node&, offset: i64) -> bool {
    if node.kind != gs::NAME || node.pos < 0 { return false; }
    let end = node.pos + node.text.len;
    let source = gs::view(node.source_text);
    return offset >= node.pos && offset < end && end <= source.len && source[node.pos..end] == gs::view(node.text);
}
fn context_node_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    for node in gs::nodes {
        if node.resolved_context < 0 || node.resolved_context >= gs::nodes.len ||
           !gs::same(node.file, current_file) || !context_name_at(node, source_offset) { continue; }
        let declaration = gs::nodes[node.resolved_context];
        if gs::same(declaration.text, node.text) && context_name_at(declaration, declaration.pos) { return node.resolved_context; }
    }
    for component in gs::components {
        if !gs::same(component.origin_file, current_file) { continue; }
        var edge = component.context.head;
        while edge >= 0 {
            let declaration = gs::edges[edge].value;
            if context_name_at(gs::nodes[declaration], source_offset) { return declaration; }
            edge = gs::edges[edge].next;
        }
    }
    return -1;
}
fn context_hover_json(context_node: i64) -> u8[>..] {
    if context_node < 0 || context_node >= gs::nodes.len { return "null"; }
    let declaration = gs::nodes[context_node];
    if declaration.a != gs::INT_TYPE && declaration.a != gs::BOOL_TYPE && declaration.a != gs::STRING_TYPE { return "null"; }
    return declared_value_hover_json("context", declaration.text, declaration.a as i32);
}
fn context_definition_json(context_node: i64) -> u8[>..] {
    if context_node < 0 || context_node >= gs::nodes.len { return "[]"; }
    let declaration = gs::nodes[context_node]; if declaration.file.len == 0 || !context_name_at(declaration, declaration.pos) { return "[]"; }
    let source = gs::view(declaration.source_text); let finish = declaration.pos + declaration.text.len;
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(declaration.file)); json::format_string(out, uri); out.append(",\"range\":"); out.append(completion_edit_range(source, declaration.pos, finish)); out.append("}]"); return out;
}
fn local_binding_hover_json(declaration_index: i64) -> u8[>..] {
    if declaration_index < 0 || declaration_index >= gs::declarations.len { return "null"; }
    let declaration = gs::declarations[declaration_index]; if declaration.resolved_type < 0 { return "null"; }
    return declared_value_hover_json(if declaration.kind == gs::CONSTANT { "let" } else { "signal" }, declaration.name, declaration.resolved_type);
}
fn local_binding_definition_json(declaration_index: i64) -> u8[>..] {
    if !scalar_binding_declaration(declaration_index) { return "[]"; }
    let declaration = gs::declarations[declaration_index];
    if declaration.expression < 0 || declaration.expression >= gs::nodes.len || declaration.name_pos < 0 { return "[]"; }
    let origin = gs::nodes[declaration.expression]; let source = gs::view(origin.source_text); let finish = declaration.name_pos + declaration.name.len;
    if origin.file.len == 0 || finish > source.len || source[declaration.name_pos..finish] != gs::view(declaration.name) { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(origin.file)); json::format_string(out, uri); out.append(",\"range\":"); out.append(completion_edit_range(source, declaration.name_pos, finish)); out.append("}]"); return out;
}
fn references_json_for_binding(declaration_index: i64, current_file: gs::Text) -> u8[>..] {
    if !scalar_binding_declaration(declaration_index) || declaration_index < 0 || declaration_index >= gs::declarations.len { return "[]"; }
    let declaration = gs::declarations[declaration_index]; if declaration.expression < 0 || declaration.expression >= gs::nodes.len || declaration.name_pos < 0 { return "[]"; }
    let origin = gs::nodes[declaration.expression]; if origin.file.len == 0 || !gs::same(origin.file, current_file) { return "[]"; }
    let source = gs::view(origin.source_text); let finish = declaration.name_pos + declaration.name.len;
    if finish > source.len || source[declaration.name_pos..finish] != gs::view(declaration.name) { return "[]"; }
    var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0; let name = gs::view(declaration.name);
    if query_include_declaration {
        if !append_reference(out, seen, first, count, gs::view(origin.file), source, declaration.name_pos, finish, name) { return "{\"referenceLimit\":true}"; }
    }
    for node in gs::nodes {
        if node.resolved_declaration != declaration_index || !gs::same(node.file, current_file) || node.pos < 0 { continue; }
        if node.kind != gs::NAME && !(node.kind == gs::ACTION && !node.flag) { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.pos, node.pos + node.text.len, name) { return "{\"referenceLimit\":true}"; }
    }
    var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
fn async_call_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    if !async_profile_file(current_file) { return -1; }
    for node in gs::nodes {
        if node.kind != gs::CALL || !gs::same(node.file, current_file) || node.pos < 0 { continue; }
        if source_offset < node.pos || source_offset >= node.pos + node.text.len { continue; }
        let index = async_compiler::find(node.text);
        if index >= 0 && gs::same(async_compiler::functions[index].file, current_file) { return index; }
    }
    return -1;
}
fn async_function_hover_json(index: i64) -> u8[>..] {
    if index < 0 || index >= async_compiler::functions.len { return "null"; }
    let function = async_compiler::functions[index]; var contents: u8[>..] = []; contents.append("**"); contents.append(if function.async { "async fn " } else { "fn " }); contents.append(gs::view(function.name)); contents.append("(");
    for parameter in function.public_arity {
        if parameter > 0 { contents.append(", "); }
        let actual = async_compiler::parameter_index(function, parameter);
        contents.append(gs::view(async_compiler::parameter_name(function, actual))); contents.append(": "); contents.append(gs::view(async_compiler::source_type_name(async_compiler::parameter_type(function, actual))));
    }
    contents.append(") -> "); contents.append(gs::view(async_compiler::source_type_name(function.result_type))); contents.append("**");
    var out: u8[>..] = []; out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
}
fn async_function_definition_json(index: i64) -> u8[>..] {
    if index < 0 || index >= async_compiler::functions.len { return "[]"; }
    let function = async_compiler::functions[index]; if function.file.len == 0 || function.name_pos < 0 { return "[]"; }
    var out: u8[>..] = []; out.append("[{\"uri\":"); let uri = file_uri(gs::view(function.file)); json::format_string(out, uri); out.append(",\"range\":"); out.append(completion_edit_range(gs::view(function.source), function.name_pos, function.name_pos + function.name.len)); out.append("}]"); return out;
}
fn async_function_at_offset(source_offset: i64, current_file: gs::Text) -> i64 {
    if !async_profile_file(current_file) { return -1; }
    for function, index in async_compiler::functions {
        if gs::same(function.file, current_file) && function.name_pos >= 0 && source_offset >= function.name_pos && source_offset < function.name_pos + function.name.len { return index; }
    }
    for node in gs::nodes {
        if node.kind != gs::CALL || !gs::same(node.file, current_file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos || gs::imported_function_index(node.text) >= 0 { continue; }
        if source_offset < node.member_name_pos || source_offset >= node.member_name_end { continue; }
        let index = async_compiler::find(node.text);
        if index >= 0 && gs::same(async_compiler::functions[index].file, current_file) { return index; }
    }
    return -1;
}
fn references_json_for_async(index: i64) -> u8[>..] {
    if index < 0 || index >= async_compiler::functions.len { return "[]"; }
    let function = async_compiler::functions[index]; if function.file.len == 0 || function.name_pos < 0 { return "[]"; }
    var out: u8[>..] = []; var seen: u8[>..] = []; var first = true; var count: i64 = 0; let name = gs::view(function.name);
    if query_include_declaration {
        if !append_reference(out, seen, first, count, gs::view(function.file), gs::view(function.source), function.name_pos, function.name_pos + function.name.len, name) { return "{\"referenceLimit\":true}"; }
    }
    for node in gs::nodes {
        if node.kind != gs::CALL || !gs::same(node.file, function.file) || node.member_name_pos < 0 || node.member_name_end <= node.member_name_pos || gs::imported_function_index(node.text) >= 0 || !gs::same(node.text, function.name) { continue; }
        if !append_reference(out, seen, first, count, gs::view(node.file), gs::view(node.source_text), node.member_name_pos, node.member_name_end, name) { return "{\"referenceLimit\":true}"; }
    }
    if first { return "[]"; } var wrapped: u8[>..] = "["; wrapped.append(out); wrapped.push(']'); return wrapped;
}
fn query_json() -> u8[>..] {
    if query_kind == 4 { return document_symbols_json(); }
    var out: u8[>..] = [];
    if query_kind == 1 {
        // The analyzer child supplies fresh parsed metadata; the context keeps
        // original byte positions rather than projected declaration offsets.
        var original: u8[>..] = []; if completion_source.len > 0 { original.append(completion_source); } else { original.append(gs::source); }
        let cursor = query_source_offset();
        var masked: u8[>..] = [];
        let lexical = if profile_colocated && completion_projection::mask_colocated_style(original, masked) { masked[..] } else { original[..] };
        var ctx = inspect_completion(lexical, cursor);
        completion_record_prop_context(ctx, lexical, cursor);
        completion_edit_json.clear(); completion_edit_json.append(completion_edit_range(original, ctx.replace_start, completion_edit_finish(original, ctx)));
        return completion_result(ctx);
    }
    var line: u8[>..] = []; var current: i64 = 0; var start: i64 = 0;
    while current < query_line && start < gs::source.len { if gs::source[start] == '\n' { current++; } start++; }
    var finish = start; while finish < gs::source.len && gs::source[finish] != '\n' && (query_kind != 5 || gs::source[finish] != '\r') { finish++; } line.append(gs::source[start..finish]);
    var cursor_ok = true; let cursor = if query_kind == 5 { cursor_byte_strict(line, query_character, cursor_ok) } else { cursor_byte(line, query_character) };
    if query_kind == 5 && !cursor_ok { return "[]"; }
    let source_offset = start + cursor;
    var found: i64 = -1; let current_file = gs::store(gs::filename);
    if query_kind == 6 { let signature, active, local = signature_call_at_offset(source_offset, current_file); return if local { async_signature_help_json(signature, active) } else { signature_help_json(signature, active) }; }
    let imported_call = imported_call_at_offset(source_offset, current_file);
    if imported_call >= 0 { return if query_kind == 3 { imported_definition_json(imported_call) } else if query_kind == 5 { references_json_for_imported(imported_call) } else { imported_hover_json(imported_call) }; }
    if query_kind == 2 || query_kind == 3 {
        if query_kind == 2 { let parameter = component_parameter_hover(source_offset, current_file); if parameter != "null" { return parameter; } }
        if query_kind == 2 { let declared = async_declared_value_hover(source_offset, current_file); if declared != "null" { return declared; } }
        let context_node = context_node_at_offset(source_offset, current_file);
        if context_node >= 0 { return if query_kind == 3 { context_definition_json(context_node) } else { context_hover_json(context_node) }; }
        let local_binding = local_binding_at_offset(source_offset, current_file);
        if local_binding >= 0 { return if query_kind == 3 { local_binding_definition_json(local_binding) } else { local_binding_hover_json(local_binding) }; }
        if query_kind == 2 { let receiver = typed_record_receiver_hover(source_offset, current_file); if receiver != "null" { return receiver; } }
        let async_call = async_call_at_offset(source_offset, current_file);
        if async_call >= 0 { return if query_kind == 3 { async_function_definition_json(async_call) } else { async_function_hover_json(async_call) }; }
        let typed_local, typed_imported = typed_record_at_offset(source_offset, current_file);
        if typed_local >= 0 { return if query_kind == 3 { local_record_definition_json(typed_local) } else { local_record_hover_json(typed_local) }; }
        if typed_imported >= 0 { return if query_kind == 3 { imported_record_definition_json(typed_imported) } else { imported_record_hover_json(typed_imported) }; }
        let async_typed_local, async_typed_imported = typed_async_record_at_offset(source_offset, current_file);
        if async_typed_local >= 0 { return if query_kind == 3 { local_record_definition_json(async_typed_local) } else { local_record_hover_json(async_typed_local) }; }
        if async_typed_imported >= 0 { return if query_kind == 3 { imported_record_definition_json(async_typed_imported) } else { imported_record_hover_json(async_typed_imported) }; }
        let imported_record = imported_record_at_offset(source_offset, current_file);
        if imported_record >= 0 { return if query_kind == 3 { imported_record_definition_json(imported_record) } else { imported_record_hover_json(imported_record) }; }
        let field_record, field_ordinal = imported_record_field_at_offset(source_offset, current_file);
        if field_record >= 0 { return if query_kind == 3 { imported_record_field_definition_json(field_record, field_ordinal) } else { imported_record_field_hover_json(field_record, field_ordinal) }; }
        let local_record = local_record_at_offset(source_offset, current_file);
        if local_record >= 0 { return if query_kind == 3 { local_record_definition_json(local_record) } else { local_record_hover_json(local_record) }; }
        let local_field_record, local_field_ordinal = local_record_field_at_offset(source_offset, current_file);
        if local_field_record >= 0 { return if query_kind == 3 { local_record_field_definition_json(local_field_record, local_field_ordinal) } else { local_record_field_hover_json(local_field_record, local_field_ordinal) }; }
        let typed_field_record, typed_field_ordinal = typed_record_member_at_offset(source_offset, current_file);
        if typed_field_record >= 0 {
            let local, imported = record_type_origin((gs::RECORD_BASE + typed_field_record) as i32);
            if imported >= 0 { return if query_kind == 3 { imported_record_field_definition_json(imported, typed_field_ordinal) } else { imported_record_field_hover_json(imported, typed_field_ordinal) }; }
            if local >= 0 { return if query_kind == 3 { local_record_field_definition_json(local, typed_field_ordinal) } else { local_record_field_hover_json(local, typed_field_ordinal) }; }
        }
        let enum_member = imported_enum_member_at_offset(source_offset, current_file);
        if enum_member >= 0 {
            let enum_index = gs::imported_members[enum_member].typ - gs::ENUM_BASE;
            if !imported_enum_visible(enum_index) || gs::imported_members[enum_member].origin_file.len == 0 { return if query_kind == 3 { "[]" } else { "null" }; }
            return if query_kind == 3 { imported_enum_member_definition_json(enum_member) } else { imported_enum_member_hover_json(enum_member) };
        }
        let enum_type = imported_enum_at_offset(source_offset, current_file);
        if enum_type >= 0 {
            if !imported_enum_visible(enum_type) || gs::imported_enums[enum_type].origin_file.len == 0 { return if query_kind == 3 { "[]" } else { "null" }; }
            return if query_kind == 3 { imported_enum_definition_json(enum_type) } else { imported_enum_hover_json(enum_type) };
        }
    }
    if query_kind == 5 {
        let context_node = context_node_at_offset(source_offset, current_file);
        if context_node >= 0 { return "[]"; }
        let local_binding = local_binding_at_offset(source_offset, current_file);
        if local_binding >= 0 { return references_json_for_binding(local_binding, current_file); }
        let field_record, field_ordinal = typed_record_member_at_offset(source_offset, current_file);
        if field_record >= 0 { return references_json_for_record_field(field_record, field_ordinal, current_file); }
        let enum_member = imported_enum_member_at_offset(source_offset, current_file);
        if enum_member >= 0 { return references_json_for_enum_member(enum_member); }
        let async_reference = async_function_at_offset(source_offset, current_file);
        if async_reference >= 0 { return references_json_for_async(async_reference); }
    }
    for component, component_index in gs::components {
        if gs::same(component.origin_file, current_file) && source_offset >= component.name_pos && source_offset < component.name_pos + gs::view(component.name).len { found = component_index; break; }
        for node in gs::nodes {
            if node.kind != gs::ELEMENT || !gs::same(node.file, current_file) || !gs::same(node.text, component.name) { continue; }
            if (source_offset >= node.pos && source_offset < node.pos + node.text.len) ||
                (node.member_name_pos >= 0 && node.member_name_end > node.member_name_pos && source_offset >= node.member_name_pos && source_offset < node.member_name_end) { found = component_index; break; }
        }
        if found >= 0 { break; }
    }
    if query_kind == 3 { return definition_json(found); }
    if query_kind == 5 { return references_json_for_component(found); }
    if found < 0 { out.append("null"); return out; }
    let component = gs::components[found]; let name = gs::view(component.name); var contents: u8[>..] = []; contents.append("**"); contents.append(name); contents.append("**"); if component.props.count > 0 { contents.append("\n\nProps: "); var p = component.props.head; var first = true; while p >= 0 { if !first { contents.append(", "); } first = false; let prop = gs::nodes[gs::edges[p].value]; contents.append(gs::view(prop.text)); contents.append(": "); if prop.a == gs::CALLBACK_TYPE { contents.append("fn("); if prop.b != gs::RESET_TYPE { contents.append(gs::view(gs::type_name(prop.b as i32))); } contents.append(")"); if prop.c != gs::RESET_TYPE { contents.append(" -> "); contents.append(gs::view(gs::type_name(prop.c as i32))); } } else { contents.append(gs::view(gs::type_name(prop.a as i32))); } p = gs::edges[p].next; } } out.append("{\"contents\":{\"kind\":\"markdown\",\"value\":"); json::format_string(out, contents); out.append("}}"); return out;
    out.append("null"); return out;
}
// Formatting is structural and uses the same verified engine as gsxfmt. It
// runs in a private worker, not through semantic analysis or generated output.
fn format_document(index: i64, width: i64, tabs: bool, print_width: i64) {
    let original = documents[index].body;
    if gandr_lsp_format_start(original, documents[index].path, width, if tabs { 1 } else { 0 }, print_width) < 0 { exit(2); }
    var output_bytes:  u8[524288] = [0; 524288];
    var format_status: i32        = 0; let size = gandr_lsp_collect(output_bytes, format_status);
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
    if completion_projection_active && path == completion_projection_path { out.append(completion_projected_body); return true; }
    for doc in documents { if doc.opened && doc.path == path { out.append(doc.body); return true; } }
    return false;
}
fn send(body: const u8[:]) { write_stdout(str("Content-Length: ", body.len, "\r\n\r\n")); write_stdout(body); gandr_lsp_flush(); }
fn id_json(node: json::Node?) -> u8[>..] {
    var out: u8[>..] = []; guard node else { out.append("null"); return out; }
    match node.val { Int value => format(out, value.v), Str value => json::format_string(out, value.s), _ => out.append("null") }; return out;
}
fn cancel_id_json(request: json::Node?) -> u8[>..] {
    var empty: u8[>..] = []; guard request else { return empty; }
    if string(request, "jsonrpc") != "2.0" { return empty; }
    let params = json::member(request, "params"); guard params else { return empty; }
    let node = json::member(params, "id"); guard node else { return empty; }
    var out: u8[>..] = [];
    match node.val {
        Int value => { format(out, value.v); },
        Str value => { json::format_string(out, value.s); },
        _ => { out.clear(); },
    }
    return out;
}
fn answer(id: const u8[:], result: const u8[:]) { send(str("{\"jsonrpc\":\"2.0\",\"id\":", id, ",\"result\":", result, "}")); }
fn error(id: const u8[:], code: i64, message: const u8[:]) { var out: u8[>..] = []; format(out, "{\"jsonrpc\":\"2.0\",\"id\":", id, ",\"error\":{\"code\":", code, ",\"message\":"); json::format_string(out, message); out.append("}}"); send(out); }
fn log(message: const u8[:]) { var out: u8[>..] = []; out.append("{\"jsonrpc\":\"2.0\",\"method\":\"window/logMessage\",\"params\":{\"type\":2,\"message\":"); json::format_string(out, message); out.append("}}"); send(out); }
fn collect_worker(output: u8[:], active_id: const u8[:], canceled: bool&) -> i64 {
    loop {
        var status: i32 = 0; let length = gandr_lsp_collect(output, status);
        if status != 2 { return if status == 1 { length } else { -1 }; }
        var input: u8[1048576] = [0; 1048576]; let input_length = gandr_lsp_take_input(input);
        if input_length < 0 { gandr_lsp_abort(); return -1; }
        var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
        let request, parse_error = json::parse(input[..input_length], nodes, decoded);
        if parse_error.len == 0 && string(request, "jsonrpc") == "2.0" && string(request, "method") == "$/cancelRequest" {
            let cancel_id = cancel_id_json(request);
            if active_id.len > 0 && cancel_id == active_id { gandr_lsp_abort(); canceled = true; return -2; }
            if cancel_id.len > 0 { deferred_mark_cancel(cancel_id); }
            if cancel_id.len > 0 { continue; }
        }
        if gandr_lsp_defer_input(input[..input_length]) < 0 {
            gandr_lsp_abort(); write_stderr("LSP deferred-input queue overflow\n"); exit(2);
        }
        if !deferred_add(request) { gandr_lsp_abort(); write_stderr("LSP deferred metadata queue overflow\n"); exit(2); }
    }
}
fn publish(index: i64, diagnostics: const u8[:], version: bool = true) {
    var out: u8[>..] = []; out.append("{\"jsonrpc\":\"2.0\",\"method\":\"textDocument/publishDiagnostics\",\"params\":{\"uri\":"); json::format_string(out, documents[index].uri);
    if version { format(out, ",\"version\":", documents[index].version); } format(out, ",\"diagnostics\":", diagnostics, "}}"); send(out);
}
fn point(line: i64, column: i64) -> u8[>..] { return str("{\"start\":{\"line\":", line, ",\"character\":", column, "},\"end\":{\"line\":", line, ",\"character\":", column, "}}"); }
fn append_lsp_record(out: u8[>..]&, result: json::Node?, index: i64, first: bool&) {
    var message:     u8[>..] = []; var code: u8[>..] = []; var line: i64 = 0; var column: i64 = 0;
    var related_uri: u8[>..] = []; var related_line: i64 = 0; var related_column: i64 = 0; var related = false;
    var help_path:   u8[>..] = []; var excerpt_text: u8[>..] = []; var excerpt_caret: i64 = 0;
    let compact_utf16, compact_utf16_ok = json::as_i64(json::member(result, "utf16Column"));
    let compact_utf16_valid = compact_utf16_ok && compact_utf16 > 0;
    message.append(string(result, "message")); code.append(string(result, "code"));
    let location = json::member(result, "location"); let file = string(location, "file");
    let source_line, line_ok = json::as_i64(json::member(location, "line")); let source_column, column_ok = json::as_i64(json::member(location, "column"));
    let help = json::member(result, "help"); help_path.append(string(help, "path"));
    let excerpt = json::member(result, "excerpt"); excerpt_text.append(string(excerpt, "text"));
    let excerpt_column, excerpt_column_ok = json::as_i64(json::member(excerpt, "caretColumn")); if excerpt_column_ok { excerpt_caret = excerpt_column; }
    if file == documents[index].path && line_ok && column_ok && source_line > 0 && source_column > 0 {
        line = source_line - 1; var points: i64 = 0;
        if compact_utf16_valid { column = compact_utf16 - 1; }
        else { for c in excerpt_text { if (c & 0xc0) == 0x80 { continue; } if points >= source_column - 1 { break; } column += if c >= 0xf0 { 2 } else { 1 }; points++; } }
    } else if file.len > 0 && file != documents[index].path { message.append(str(" (in ", file)); if line_ok { format(message, ":", source_line); } message.push(')'); }
    if file.len > 0 && file != documents[index].path && line_ok && column_ok && source_line > 0 && source_column > 0 && (excerpt_text.len > 0 || compact_utf16_valid) {
        related_uri.append(file_uri(file)); related_line = source_line - 1; var points: i64 = 0;
        if compact_utf16_valid { related_column = compact_utf16 - 1; }
        else { for c in excerpt_text { if (c & 0xc0) == 0x80 { continue; } if points >= source_column - 1 { break; } related_column += if c >= 0xf0 { 2 } else { 1 }; points++; } }
        related = true;
    }
    let hint = string(result, "hint"); if hint.len > 0 { message.append(str("\n", hint)); }
    if !first { out.push(','); } first = false;
    format(out, "{\"range\":", point(line, column), ",\"severity\":1,\"source\":\"gandr\",\"message\":"); json::format_string(out, message);
    if code.len > 0 { out.append(",\"code\":"); json::format_string(out, code); }
    if help_path.len > 0 || excerpt_text.len > 0 {
        out.append(",\"data\":{"); var first_data = true;
        if help_path.len > 0 { out.append("\"help\":{\"path\":"); json::format_string(out, help_path); out.append("}"); first_data = false; }
        if excerpt_text.len > 0 { if !first_data { out.push(','); } out.append("\"excerpt\":{\"text\":"); json::format_string(out, excerpt_text); format(out, ",\"caretColumn\":", excerpt_caret, ",\"columnUnit\":\"unicode-codepoint\"}"); }
        out.push('}');
    }
    if related { format(out, ",\"relatedInformation\":[{\"location\":{\"uri\":"); json::format_string(out, related_uri); format(out, ",\"range\":", point(related_line, related_column), "},\"message\":"); json::format_string(out, message); out.append("}]"); }
    out.push('}');
}
fn diagnose(index: i64) {
    let child = gandr_lsp_fork(); if child == 0 { analyze_document(documents[index].path); gandr_lsp_flush(); exit(0); }
    var buffer:      u8[524288] = [0; 524288]; var canceled = false; let length = if child > 0 { collect_worker(buffer, [], canceled) } else { -1 };
    var message:     u8[>..]    = []; var code: u8[>..] = []; var line: i64 = 0; var column: i64 = 0;
    var related_uri: u8[>..]    = []; var related_line: i64 = 0; var related_column: i64 = 0; var related = false;
    var help_path:   u8[>..]    = []; var excerpt_text: u8[>..] = []; var excerpt_caret: i64 = 0;
    if length < 0 { message.append("Compiler analysis did not complete within the native worker limit"); }
    else {
        var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let result, parse_error = json::parse(buffer[..length], nodes, decoded);
        if parse_error.len > 0 { message.append("Compiler analysis returned an invalid diagnostic"); }
        else {
            if result {
                match result.val {
                    Arr => {
                        var diagnostics: u8[>..] = []; diagnostics.push('['); var first = true; let item = result.first; var current = item;
                        while current { append_lsp_record(diagnostics, current, index, first); current .= current.next; }
                        diagnostics.push(']'); if !first { publish(index, diagnostics); return; }
                    },
                    _ => {},
                }
            }
            let ok, valid = json::as_bool(json::member(result, "ok")); if valid && ok {
                let semantic, known = json::as_bool(json::member(result, "semantic"));
                if known && !semantic && !documents[index].warned { log("Parsed declarations; semantic checking requires an open consuming zero-prop entry"); documents[index].warned = true; }
                publish(index, "[]"); return;
            }
            if result {
                match result.val {
                    Obj => {
                        var diagnostics: u8[>..] = []; diagnostics.push('['); var first = true;
                        append_lsp_record(diagnostics, result, index, first); diagnostics.push(']'); publish(index, diagnostics); return;
                    },
                    _ => {},
                }
            }
            message.append("Compiler analysis returned an unsupported diagnostic shape");
        }
    }
    var diagnostics: u8[>..] = []; diagnostics.append("[{\"range\":"); diagnostics.append(point(0, 0)); diagnostics.append(",\"severity\":1,\"source\":\"gandr\",\"message\":");
    json::format_string(diagnostics, if length < 0 { "Compiler analysis did not complete within the native worker limit" } else { "Compiler analysis returned an invalid diagnostic" }); diagnostics.append("}]"); publish(index, diagnostics);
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
    else if !apply_document_changes(params, documents[index].body, body) { log("invalid incremental document change; keeping the last valid source"); return; }
    if body.len > 262144 || !text::valid_utf8(body) { log("document must be valid UTF-8 and at most256 KiB"); return; }
    documents[index].uri.clear(); documents[index].uri.append(uri); documents[index].path.clear(); documents[index].path.append(path);
    documents[index].body.clear(); documents[index].body.append(body); documents[index].version = version; documents[index].opened = true;
    // Recheck open roots too: an unsaved imported component can affect them.
    for doc, i in documents { if doc.opened { diagnose(i); } }
}
fn run() {
    active = true; var cwd: u8[8192] = [0; 8192]; let cwd_length = gandr_lsp_cwd(cwd); if cwd_length <= 0 { write_stderr("cannot read language-server working directory\n"); exit(2); } working_directory.append(cwd[..cwd_length]);
    let argv = args(); var i: i64 = 2;
    while i < argv.len {
        if argv[i] == "--include" || argv[i] == "--root" || argv[i] == "--functions" || argv[i] == "--support" || argv[i] == "--server-functions" || argv[i] == "--support-namespace" {
            if i + 1 >= argv.len { write_stderr("gsxc --lsp option requires a value\n"); exit(2); }
            if argv[i] == "--include" { includes.push(argv[i + 1]); }
            else if argv[i] == "--root" { root_name.append(argv[i + 1]); }
            else if argv[i] == "--functions" { profile_functions.append(profile_path(argv[i + 1])); }
            else if argv[i] == "--support" { profile_support.append(profile_path(argv[i + 1])); }
            else if argv[i] == "--server-functions" { profile_server.append(profile_path(argv[i + 1])); }
            else { profile_support_name.append(argv[i + 1]); }
            i += 2; continue;
        }
        if argv[i] == "--async" { profile_async = true; i++; continue; }
        if argv[i] == "--async-view" { profile_async_view = true; i++; continue; }
        if argv[i] == "--actions" { profile_actions = true; i++; continue; }
        if argv[i] == "--stream-output" { profile_stream = true; i++; continue; }
        if argv[i] == "--native-host" { profile_native_host = true; i++; continue; }
        if argv[i] == "--private-colocated-css" { if profile_colocated { write_stderr("--private-colocated-css may be specified only once\n"); exit(2); } profile_colocated = true; i++; continue; }
        if argv[i] == "--async-timeout-ms" {
            if i + 1 >= argv.len { write_stderr("--async-timeout-ms requires an integer from 1 to 60000\n"); exit(2); }
            let value, ok = parse_int(argv[i + 1]); if !ok || value < 1 || value > 60000 { write_stderr("--async-timeout-ms requires an integer from 1 to 60000\n"); exit(2); }
            profile_timeout = value; profile_timeout_seen = true; i += 2; continue;
        }
        if argv[i] == "--diagnostics" { if i + 1 >= argv.len || (argv[i + 1] != "text" && argv[i + 1] != "json") { write_stderr("--diagnostics requires text or json\n"); exit(2); } i += 2; continue; }
        write_stderr("gsxc --lsp accepts --include/--root and the existing async profile flags\n"); exit(2);
    }
    if (profile_async && (profile_async_view || profile_actions)) || (profile_actions && profile_async_view) { write_stderr("choose one of --async, --async-view or --actions\n"); exit(2); }
    if profile_async && profile_functions.len > 0 { write_stderr("--functions requires --async-view or --actions\n"); exit(2); }
    if profile_functions.len > 0 && !profile_async_view && !profile_actions { write_stderr("function declarations require an async profile\n"); exit(2); }
    if profile_stream && !profile_async_view { write_stderr("--stream-output requires --async-view\n"); exit(2); }
    if profile_timeout_seen && !profile_async && !profile_async_view && !profile_actions { write_stderr("--async-timeout-ms requires an async profile\n"); exit(2); }
    if profile_native_host && profile_server.len == 0 { write_stderr("--native-host requires --server-functions\n"); exit(2); }
    if profile_actions && includes.len > 0 { write_stderr("--actions cannot combine with --include\n"); exit(2); }
    if profile_actions && profile_server.len == 0 { write_stderr("--actions requires --server-functions\n"); exit(2); }
    if profile_server.len > 0 && !profile_async_view && !profile_actions { write_stderr("--server-functions requires --async-view or --actions\n"); exit(2); }
    if profile_async && profile_support.len == 0 { write_stderr("--async requires --support\n"); exit(2); }
    if profile_colocated && (profile_async || profile_async_view || profile_actions || profile_stream || profile_native_host || profile_functions.len > 0 || profile_support.len > 0 || profile_server.len > 0) { write_stderr("--private-colocated-css requires the default synchronous LSP profile\n"); exit(2); }
    let sync_owned = profile_async_view && profile_functions.len == 0 && profile_server.len == 0 && !profile_stream && !profile_actions;
    if (profile_async_view || profile_actions) && !sync_owned && (profile_functions.len == 0 || profile_support.len == 0) { write_stderr("async document profiles require --functions and --support\n"); exit(2); }
    if profile_async_view && includes.len > 0 { write_stderr("--async-view cannot combine with --include\n"); exit(2); }
    var initialized = false; var stopped = false;
    loop {
        var input:       u8[1048576] = [0; 1048576]; let length = gandr_lsp_read(input); if length == 0 { return; } if length < 0 { write_stderr("invalid or oversized LSP frame\n"); exit(2); }
        var deferred_id: u8[>..]     = []; var deferred_canceled = false;
        if gandr_lsp_was_deferred() != 0 {
            if !deferred_take(deferred_id, deferred_canceled) { write_stderr("deferred frame metadata mismatch\n"); exit(2); }
            if deferred_canceled { error(deferred_id, -32800, "Request cancelled"); continue; }
        }
        var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let request, parse_error = json::parse(input[..length], nodes, decoded);
        if parse_error.len > 0 { error("null", -32700, "Invalid JSON"); continue; }
        let id_node = json::member(request, "id"); let id = id_json(id_node); let method = string(request, "method"); let params = json::member(request, "params");
        if string(request, "jsonrpc") != "2.0" || method.len == 0 { error(id, -32600, "Invalid JSON-RPC request"); continue; }
        if method == "exit" { if !stopped { exit(1); } return; }
        if method == "initialize" {
            if initialized { error(id, -32600, "Already initialized"); continue; } initialized = true;
            answer(id, "{\"capabilities\":{\"positionEncoding\":\"utf-16\",\"textDocumentSync\":{\"openClose\":true,\"change\":2},\"completionProvider\":{\"triggerCharacters\":[\"<\",\"/\",\" \",\".\",\":\"]},\"signatureHelpProvider\":{\"triggerCharacters\":[\"(\",\",\"]},\"hoverProvider\":true,\"definitionProvider\":true,\"referencesProvider\":true,\"documentSymbolProvider\":true,\"documentFormattingProvider\":true,\"documentOnTypeFormattingProvider\":{\"firstTriggerCharacter\":\">\",\"moreTriggerCharacter\":[]}},\"serverInfo\":{\"name\":\"Gandr compiler\",\"version\":\"0.1\"}}"); continue;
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
            active_request_id.clear(); active_request_id.append(id); var canceled = false;
            var buffer: u8[524288] = [0; 524288]; let length = if child > 0 { collect_worker(buffer, active_request_id, canceled) } else { -1 };
            active_request_id.clear();
            if canceled { error(id, -32800, "Request cancelled"); continue; }
            if length > 0 && buffer[0] == '[' { let size = if buffer[length - 1] == '\n' { length - 1 } else { length }; answer(id, buffer[..size]); }
            else { log("Formatting produced no safe edit; document left unchanged"); answer(id, "[]"); }
            continue;
        }
        if method == "textDocument/completion" || method == "textDocument/signatureHelp" || method == "textDocument/hover" || method == "textDocument/definition" || method == "textDocument/references" || method == "textDocument/documentSymbol" || method == "textDocument/onTypeFormatting" {
            let document = json::member(params, "textDocument"); let uri = string(document, "uri"); let index = find_document(uri);
            if method == "textDocument/references" {
                let context = json::member(params, "context"); let include, include_ok = json::as_bool(json::member(context, "includeDeclaration"));
                if !context || !include_ok { error(id, -32602, "textDocument/references requires context.includeDeclaration boolean"); continue; }
                query_include_declaration = include;
            }
            if index < 0 { answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/references" || method == "textDocument/documentSymbol" { "[]" } else { "null" }); continue; }
            let position = json::member(params, "position"); let line, line_ok = json::as_i64(json::member(position, "line")); let character, character_ok = json::as_i64(json::member(position, "character"));
            if method != "textDocument/documentSymbol" && (!line_ok || !character_ok || line < 0 || character < 0) { answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/references" || method == "textDocument/documentSymbol" { "[]" } else { "null" }); continue; }
            if profile_colocated && (method == "textDocument/completion" || method == "textDocument/onTypeFormatting") {
                let request_offset = document_source_offset(index, line, character);
                if request_offset >= 0 && completion_projection::inside_colocated_style(documents[index].body, request_offset) {
                    answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else { "[]" }); continue;
                }
            }
            if method == "textDocument/onTypeFormatting" { let edits: u8[>..] = if string(params, "ch") == ">" { tolerant_on_type_json(index, line, character) } else { "[]" }; answer(id, edits); continue; }
            set_query(if method == "textDocument/documentSymbol" { 4 } else if method == "textDocument/completion" { 1 } else if method == "textDocument/signatureHelp" { 6 } else if method == "textDocument/definition" { 3 } else if method == "textDocument/references" { 5 } else { 2 }, line, character);
            let child = gandr_lsp_fork(); if child == 0 { if method == "textDocument/completion" { prepare_completion_projection(index, line, character); } analyze_document(documents[index].path); gandr_lsp_flush(); exit(0); }
            let completed_kind = query_kind;
            active_request_id.clear(); active_request_id.append(id); var canceled = false;
            var buffer: u8[524288] = [0; 524288]; let length = if child > 0 { collect_worker(buffer, active_request_id, canceled) } else { -1 }; clear_query(); active_request_id.clear();
            if canceled { error(id, -32800, "Request cancelled"); continue; }
            if length > 0 {
                let size = if buffer[length - 1] == '\n' { length - 1 } else { length };
                let payload = buffer[..size];
                // The analyzer also emits diagnostic objects on failure.  They
                // are publishDiagnostics input, never query results.
                let valid = if completed_kind == 1 { starts_with(payload, "{\"items\":[") } else if completed_kind == 2 { starts_with(payload, "null") || starts_with(payload, "{\"contents\":") } else if completed_kind == 3 { payload == "[]" || starts_with(payload, "[{\"uri\":") } else if completed_kind == 5 { payload == "[]" || starts_with(payload, "[{\"uri\":") || payload == "{\"referenceLimit\":true}" } else if completed_kind == 6 { payload == "null" || starts_with(payload, "{\"signatures\":[") } else { payload == "[]" || starts_with(payload, "[{\"name\":") };
                if completed_kind == 5 && payload == "{\"referenceLimit\":true}" { error(id, -32803, "textDocument/references exceeded the 512-location or 64KiB result limit"); continue; }
                if size > 0 && valid { answer(id, payload); continue; }
            }
            if method == "textDocument/completion" {
                // If the real analyzer rejects an incomplete buffer, fall
                // back to lexical context without inventing declarations.
                answer(id, tolerant_completion_json(index, line, character)); continue;
            }
            answer(id, if method == "textDocument/completion" { "{\"isIncomplete\":false,\"items\":[]}" } else if method == "textDocument/definition" || method == "textDocument/references" || method == "textDocument/documentSymbol" || method == "textDocument/onTypeFormatting" { "[]" } else { "null" }); continue;
        }
        if id_node { error(id, -32601, "Method not supported by this LSP profile"); }
    }
}
