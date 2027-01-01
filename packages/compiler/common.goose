namespace gs;
import std;
import text from "../runtime/tasks/third_party/goose_text";
import os;
import json;

// The compiler and formatter share the same CSS delimiter rules.
fn css_style_end(bytes: const u8[:], start: i64) -> i64 {
    var i = start;
    var quote: u8 = 0;
    var comment_open = false;
    while i < bytes.len {
        let c = bytes[i];
        if comment_open {
            if i + 1 < bytes.len && bytes[i..i + 2] == "*/" { comment_open = false; i += 2; } else { i++; }
            continue;
        }
        if quote != 0 {
            if c == '\\' { i = min(i + 2, bytes.len); }
            else if c == quote { quote = 0; i++; }
            else { i++; }
            continue;
        }
        if i + 1 < bytes.len && bytes[i..i + 2] == "/*" { comment_open = true; i += 2; continue; }
        if c == '"' || c == 39 { quote = c; i++; continue; }
        if c == '\\' { i = min(i + 2, bytes.len); continue; }
        if i + 8 <= bytes.len && bytes[i..i + 8] == "</style>" { return i; }
        i++;
    }
    return -1;
}

// Handles, never references, cross arena growth or recursive calls.
struct Text { start: i64 = 0, len: i64 = 0 }
var source:       u8[>..] = [];
var filename:     u8[>..] = [];
var text_arena:   u8[>..] = [];
var parse_file:   Text    = Text {};
var parse_source: Text    = Text {};
// Raw bytes are retained for dependency provenance before load_source's
// newline normalization. Generated code uses normalized text; cache metadata
// must identify the exact authored file bytes.
var raw_source_hash: Text = Text {};
// Explicit GSX module imports are resolved by modules.goose before lowering.
struct ModuleImport { path: Text, owner: Text, alias: Text, ordinary: bool = false, path_pos: i64 = -1 }
var module_imports:   ModuleImport[>..] = [];
var module_loaded:    Text[>..]         = [];
var module_hashes:    Text[>..]         = [];
var module_active:    Text[>..]         = [];
var module_signature: u8[>..]           = [];
var module_emit_root: Text              = Text {};
// Direct and nested record leaves share a deterministic compiler-local token
// table. The token is transient publication metadata; State layout is stable.
// A full table falls back to whole-record publication rather than risking a
// collision or silently suppressing a binding.
var leaf_path_keys: Text[>..] = [];
fn leaf_bit(index: i64) -> u64 { if index < 0 || index >= 64 { return 0; } return (1 as u64) << index; }
const ENUM_BASE: i32 = 2000;
struct ImportedEnumMember {
    name:              Text, typ: i32, value: i64,
    origin_file:       Text = Text {}, origin_line: i64 = -1, origin_character: i64 = -1,
    origin_name_units: i64  = 0,
}
struct ImportedEnum {
    name:              Text, typ: i32, members: List,
    origin_file:       Text = Text {}, origin_line: i64 = -1, origin_character: i64 = -1,
    origin_name_units: i64  = 0, server_only: bool = false,
}
struct ImportedFunction {
    name:              Text, module: Text, arity: i32 = 0,
    result:            i32                            = INT_TYPE, foreign_result: Text = Text {}, adapter: Text = Text {},
    origin_file:       Text                           = Text {}, origin_line: i64 = -1, origin_character: i64 = -1,
    origin_name_units: i64                            = 0, parameter_base: i64 = 0,
}
// Imported record text caps are compiler-local metadata. They are kept beside
// the imported record rather than in generic AST node slots so later lowering
// cannot accidentally interpret a capacity as an expression child.
struct ImportedRecord {
    name:              Text, foreign: Text, typ: i32, text_caps: i32[8] = [0; 8],
    field_base:        i64                                              = 0, field_count: i64 = 0,
    origin_file:       Text                                             = Text {}, origin_line: i64 = -1, origin_character: i64 = -1,
    origin_name_units: i64                                              = 0,
}
// Compact per-field origins for imported records. Names and types remain in
// the normal record table; this arena stores only source coordinates.
struct ImportedRecordFieldOrigin { line: i64 = -1, character: i64 = -1 }
struct ImportedModule { alias: Text, path: Text, native_only: bool = false }
var imported_modules:              ImportedModule[>..]            = [];
var imported_enums:                ImportedEnum[>..]              = [];
var imported_enum_names:           Text[>..]                      = [];
var imported_enum_short_names:     Text[>..]                      = [];
var imported_members:              ImportedEnumMember[>..]        = [];
var imported_functions:            ImportedFunction[>..]          = [];
var imported_parameter_types:      i32[>..]                       = [];
var imported_records:              ImportedRecord[>..]            = [];
var imported_record_field_origins: ImportedRecordFieldOrigin[>..] = [];
var imported_module_alias:         Text                           = Text {};
fn imported_record_text_cap(typ: i32, index: i64) -> i32 {
    for item in imported_records { if item.typ == typ && index >= 0 && index < 8 { return item.text_caps[index]; } }
    return 0;
}
fn imported_parameter_type(function: const ImportedFunction&, index: i64) -> i32 {
    return imported_parameter_types[function.parameter_base + index];
}
// B084 structured diagnostics: default mode remains the historical stderr
// text; JSON mode emits one fail-fast record on stdout.
var diagnostics_mode: i32  = 0;
var diagnostic_hint:  Text = Text {};
// Stable codes are deliberately opt-in at the existing repair sites.  An
// unclassified failure keeps a null code rather than pretending that a
// message-to-code mapping is complete.
var diagnostic_code: Text = Text {};
fn view(t: Text) -> const u8[:] { text_arena[t.start..t.start + t.len] }
fn store(bytes: const u8[:]) -> Text {
    let t = Text { start: text_arena.len, len: bytes.len };
    text_arena.append(bytes);
    return t;
}
fn eq(t: Text, bytes: const u8[:]) -> bool { view(t) == bytes }
fn same(a: Text, b: Text) -> bool { view(a) == view(b) }
fn number(n: i64) -> Text { var out: u8[>..] = []; format(out, n); return store(out); }
fn unsigned(n: u64) -> Text { var out: u8[>..] = []; format(out, n); return store(out); }
fn cat(a: Text, b: Text = Text {}, c: Text = Text {}, d: Text = Text {}, e: Text = Text {}, f: Text = Text {}, g: Text = Text {}) -> Text {
    var out: u8[>..] = [];
    for t in [a, b, c, d, e, f, g] { out.append(view(t)); }
    return store(out);
}
fn quoted(t: Text) -> Text { var out: u8[>..] = []; json::format_string(out, view(t)); return store(out); }
fn html_escape(t: Text, quotes: bool = false) -> Text {
    var out: u8[>..] = [];
    let bytes = view(t); var start: i64 = 0; var i: i64 = 0;
    while i < bytes.len {
        let c = bytes[i];
        if c == '&' || c == '<' || c == '>' || (quotes && (c == '"' || c == 39)) {
            if i > start { out.append(bytes[start..i]); }
            if c == '&' { out.append("&amp;"); }
            else if c == '<' { out.append("&lt;"); }
            else if c == '>' { out.append("&gt;"); }
            else if c == '"' { out.append("&quot;"); }
            else { out.append("&#x27;"); }
            i++; start = i;
        } else { i++; }
    }
    if start < bytes.len { out.append(bytes[start..]); }
    return store(out);
}
// Stable repair codes point at offline, version-matched guidance shipped with
// the framework. Keep this mapping explicit and shared by every formatter.
fn diagnostic_help_for(code: const u8[:]) -> const u8[:] {
    if code == "GSX001" { return "docs/diagnostics/GSX001.md"; }
    if code == "GSX002" { return "docs/diagnostics/GSX002.md"; }
    if code == "GANDR-M001" { return "docs/diagnostics/GANDR-M001.md"; }
    if code == "GANDR-M002" { return "docs/diagnostics/GANDR-M002.md"; }
    if code == "GANDR-M004" { return "docs/diagnostics/GANDR-M004.md"; }
    if code == "GANDR-M005" { return "docs/diagnostics/GANDR-M005.md"; }
    if code == "GANDR-M006" { return "docs/diagnostics/GANDR-M006.md"; }
    if code == "GANDR-M007" { return "docs/diagnostics/GANDR-M007.md"; }
    if code == "GANDR-M008" { return "docs/diagnostics/GANDR-M008.md"; }
    if code == "GANDR-M009" { return "docs/diagnostics/GANDR-M009.md"; }
    if code == "GANDR-M010" { return "docs/diagnostics/GANDR-M010.md"; }
    if code == "GANDR-M011" { return "docs/diagnostics/GANDR-M011.md"; }
    if code == "GANDR-M012" { return "docs/diagnostics/GANDR-M012.md"; }
    if code == "GANDR-M013" { return "docs/diagnostics/GANDR-M013.md"; }
    if code == "GANDR-M015" { return "docs/diagnostics/GANDR-M015.md"; }
    if code == "GANDR-M016" { return "docs/diagnostics/GANDR-M016.md"; }
    if code == "GANDR-M017" { return "docs/diagnostics/GANDR-M017.md"; }
    if code == "GANDR-M018" { return "docs/diagnostics/GANDR-M018.md"; }
    if code == "GANDR-M019" { return "docs/diagnostics/GANDR-M019.md"; }
    if code == "GANDR-M020" { return "docs/diagnostics/GANDR-M020.md"; }
    if code == "GANDR-M022" { return "docs/diagnostics/GANDR-M022.md"; }
    if code == "GANDR-M023" { return "docs/diagnostics/GANDR-M023.md"; }
    if code == "GANDR-M024" { return "docs/diagnostics/GANDR-M024.md"; }
    if code == "GANDR-M026" { return "docs/diagnostics/GANDR-M026.md"; }
    if code == "GANDR-R001" { return "docs/diagnostics/GANDR-R001.md"; }
    if code == "GANDR-R002" { return "docs/diagnostics/GANDR-R002.md"; }
    if code == "GANDR-R003" { return "docs/diagnostics/GANDR-R003.md"; }
    if code == "GANDR-R004" { return "docs/diagnostics/GANDR-R004.md"; }
    if code == "GANDR-R005" { return "docs/diagnostics/GANDR-R005.md"; }
    return "";
}
fn diagnostic_help_path() -> Text { let path = diagnostic_help_for(view(diagnostic_code)); if path.len == 0 { return Text {}; } return store(path); }
// Shared machine-readable record formatter used by the CLI and the bounded
// LSP preflight. Keeping this here prevents editor-only diagnostics from
// drifting from the format-1 source provenance contract.
fn diagnostic_utf16_column(authored: const u8[:], line_start: i64, pos: i64) -> i64 {
    var units: i64 = 1; var i: i64 = line_start;
    while i < min(pos, authored.len) {
        let c = authored[i];
        if (c & 0xc0) != 0x80 { units += if c >= 0xf0 { 2 } else { 1 }; }
        i++;
    }
    return units;
}
fn diagnostic_json_record(message: const u8[:], code: const u8[:], file: const u8[:], authored: const u8[:], pos: i64, hint_text: const u8[:], compact_requested: bool = false) -> u8[>..] {
    var out: u8[>..] = []; out.append("{\"format\":1,\"severity\":\"error\",\"message\":"); json::format_string(out, message);
    out.append(",\"code\":"); if code.len > 0 { json::format_string(out, code); } else { out.append("null"); }
    let has_location = pos >= 0 && pos <= authored.len; out.append(",\"location\":");
    if has_location { out.append("{\"file\":"); json::format_string(out, file); out.append(",\"line\":"); var line: i64 = 1; var column: i64 = 1;
        for i in min(pos, authored.len) { if authored[i] == '\n' { line++; column = 1; } else if (authored[i] & 0xc0) != 0x80 { column++; } }
        format(out, line, ",\"column\":", column, ",\"columnUnit\":\"unicode-codepoint\"}");
    } else { out.append("null"); }
    out.append(",\"excerpt\":");
    var compact = false; var compact_utf16: i64 = 0;
    if has_location { var line_start: i64 = pos; while line_start > 0 && authored[line_start - 1] != '\n' { line_start--; }
        var line_end: i64 = pos; while line_end < authored.len && authored[line_end] != '\n' { line_end++; }
        let prefix_end = min(pos, line_end); let utf16_valid = text::valid_utf8(authored[line_start..prefix_end]);
        compact = compact_requested && utf16_valid; if compact { compact_utf16 = diagnostic_utf16_column(authored, line_start, pos); }
        if compact { out.append("null"); }
        else if text::valid_utf8(authored[line_start..line_end]) { var caret: i64 = 1; var i: i64 = line_start; while i < min(pos, line_end) { if (authored[i] & 0xc0) != 0x80 { caret++; } i++; }
            out.append("{\"text\":"); json::format_string(out, authored[line_start..line_end]); format(out, ",\"caretColumn\":", caret, ",\"columnUnit\":\"unicode-codepoint\"}");
        } else { out.append("null"); }
    } else { out.append("null"); }
    if compact { format(out, ",\"utf16Column\":", compact_utf16); }
    if hint_text.len > 0 { out.append(",\"hint\":"); json::format_string(out, hint_text); }
    let help = diagnostic_help_for(code); if help.len > 0 { out.append(",\"help\":{\"path\":"); json::format_string(out, help); out.append("}"); }
    out.push('}'); return out;
}
fn fail(message: const u8[:], pos: i64 = -1) {
    var out: u8[>..] = [];
    if diagnostics_mode == 1 {
        out.append(diagnostic_json_record(message, view(diagnostic_code), filename, source, pos, view(diagnostic_hint)));
        out.append("\n"); write_stdout(out); exit(1);
    }
    format(out, filename, ":");
    if pos >= 0 && pos <= source.len {
        var line: i64 = 1; var column: i64 = 1;
        for i in min(pos, source.len) { if source[i] == '\n' { line++; column = 1; } else if (source[i] & 0xc0) != 0x80 { column++; } }
        format(out, line, ":", column, ": ");
    }
    format(out, message);
    if diagnostic_hint.len > 0 { out.append(" ["); out.append(view(diagnostic_hint)); out.append("]"); }
    out.push('\n'); write_stderr(out); exit(1);
}
fn error(t: Text, pos: i64 = -1) { fail(view(t), pos); }
fn hint(t: const u8[:]) { diagnostic_hint = store(t); }
fn hint_code(code: const u8[:], t: const u8[:]) { diagnostic_code = store(code); diagnostic_hint = store(t); }
fn is_space(c: u8) -> bool { c == ' ' || (c >= 9 && c <= 13) || (c >= 28 && c <= 31) }
fn space_width(pos: i64) -> i64 {
    let c = source[pos];
    if is_space(c) { return 1; }
    if pos + 1 < source.len && c == 0xc2 && (source[pos + 1] == 0x85 || source[pos + 1] == 0xa0) { return 2; }
    if pos + 2 < source.len {
        let b = source[pos + 1]; let d = source[pos + 2];
        if c == 0xe1 && b == 0x9a && d == 0x80 { return 3; }
        if c == 0xe2 && b == 0x80 && ((d >= 0x80 && d <= 0x8a) || d == 0xa8 || d == 0xa9 || d == 0xaf) { return 3; }
        if c == 0xe2 && b == 0x81 && d == 0x9f { return 3; }
        if c == 0xe3 && b == 0x80 && d == 0x80 { return 3; }
    }
    return 0;
}
fn validate_utf8() {
    let invalid = text::validate_utf8(source);
    if invalid >= 0 { fail("source must be valid UTF-8", invalid); }
}
fn name_start(c: u8) -> bool { c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') }
fn name_char(c: u8) -> bool { name_start(c) || (c >= '0' && c <= '9') }

const NUM:         i32 = 1; const BOOL: i32 = 2; const STRING: i32 = 3; const NAME: i32 = 4;
const READ:        i32 = 5; const UNARY: i32 = 6; const BINARY: i32 = 7; const CONDITIONAL: i32 = 8;
const TYPED:       i32 = 9; const HANDLER: i32 = 10; const ACTION: i32 = 11;
const UNTRACK:     i32 = 16; const EFFECT: i32 = 17; const PRINT: i32 = 18;
const EFFECT_LET:  i32 = 32; const EFFECT_CLEANUP: i32 = 33;
const STAGED:      i32 = 19; const FLUSH: i32 = 20; const LATEST: i32 = 21;
const FLUSH_SCOPE: i32 = 30;
// Lifecycle registrations are compiler-owned one-shot entries. They are
// deliberately distinct from ordinary action/flush nodes so the owner can
// preserve them outside the serialized State image.
const ON_FLUSH: i32 = 34; const ON_SETTLED: i32 = 35;
const ELEMENT:  i32 = 12; const ATTR: i32 = 13; const TEXT: i32 = 14; const INTERPOLATION: i32 = 15; const FRAGMENT: i32 = 16;
const SIGNAL:   i32 = 1; const MEMO: i32 = 2; const PROP: i32 = 3; const SETTER: i32 = 4; const CONTEXT: i32 = 12;
const INFERRED: i32 = 5; const CONSTANT: i32 = 6; const CALLBACK: i32 = 7; const REF_DECL: i32 = 8;
const INT_TYPE: i32 = 1; const BOOL_TYPE: i32 = 2; const STRING_TYPE: i32 = 3; const RESOURCE_TYPE: i32 = 13;
// RequestContext is a compiler-supplied, server-only value.  It is represented
// by the request id in the native task frame; it never enters the browser RPC
// payload or the public function arity.
const REQUEST_CONTEXT_TYPE: i32 = 11;
const OWNED_TEXT_TYPE:      i32 = 10;
const EVENT_TYPE:           i32 = 6; const EVENT_TARGET_TYPE: i32 = 7;
// Reserved only by the bounded async-view Errored lowering.
const FAILURE_INFO_TYPE: i32 = 8; const RESET_TYPE: i32 = 9;
// B011's first callback shape is a synchronous, non-escaping i64 handler.
const CALLBACK_TYPE: i32 = 5;
// Browser refs are compiler-owned logical slots, never serialized State.
const REF_TYPE:  i32 = 14;
const RECORD:    i32 = 22; const ARRAY: i32 = 23; const MEMBER: i32 = 24; const INDEX: i32 = 25; const ROW_BLOCK: i32 = 26;
const CLASS_MAP: i32 = 27;
const ITEM:      i32 = 7;
// Experimental client collection profile; the bounded resumable backend remains separate.
var collection_mode:       bool = false;
var collection_async_mode: bool = false;
// Opt-in B234 output lowering. Metadata is captured during the authored GSX
// traversal; it is never reconstructed from html_code.
var stream_output_mode: bool = false;
const STREAM_TEXT:  i32 = 1; const STREAM_OPEN: i32 = 2; const STREAM_CLOSE: i32 = 3;
const STREAM_VALUE: i32 = 4; const STREAM_COMPONENT_OPEN: i32 = 5; const STREAM_COMPONENT_CLOSE: i32 = 6;
const STREAM_LEAF:  i32 = 7;
struct StreamNode { kind: i32 = 0, tag: Text = Text {}, text: Text = Text {}, value: Text = Text {}, fallback: Text = Text {}, typ: i32 = 0, deps: u64 = 0, binding: i64 = -1, parent: i64 = -1, instance: i64 = -1, pos: i64 = -1, reveal_group: i32 = -1, reveal_order: i32 = 0, reveal_slot: i32 = -1, reveal_count: i32 = 0 }
var stream_nodes:        StreamNode[>..] = [];
var stream_parent:       i64             = -1;
var stream_reveal_group: i32             = -1; var stream_reveal_next: i32 = 0; var stream_reveal_order: i32 = 0; var stream_reveal_slot: i32 = -1; var stream_reveal_count: i32 = 0;
fn stream_add(n: StreamNode) -> i64 { if !stream_output_mode { return -1; } n.parent = stream_parent; let id = stream_nodes.len; stream_nodes.push(n); return id; }
fn stream_enter(id: i64) { if stream_output_mode { stream_parent = id; } }
fn stream_leave(parent: i64) { if stream_output_mode { stream_parent = parent; } }
// Static Markdown templates use the shared parser, then erase metadata/slots.
// Runtime GSX composition reuses the same Children marker.
var content_mode:       bool = false;
var route_layout_count: i64  = 0;
const CHILDREN_TYPE: i32 = 4;
var async_mode:      bool = false;
var async_view_mode: bool = false;
// Private B007 job-free conditional owner; it retains async-view lowering
// rules for Show/component lifetimes without importing task machinery.
var sync_owned_view_mode: bool = false;
// Server-function imports are appended after shared imports. Browser model
// emission sets async_browser_emit so private imports never enter its source.
var async_server_module_start:   i64  = -1;
var async_server_function_start: i64  = -1;
var async_browser_emit:          bool = false;
var actions_mode:                bool = false;
// Development-only logical state export/seed ABI.  This is intentionally
// separate from production resumption and is restricted by gsxc to one
// synchronous scalar root.
var dev_state_mode: bool = false;
// The normal GSX effect profile may import one ordinary Goose support module.
// It is enabled only when an effect registers cleanup; calls remain ordinary
// generated Goose calls and are type-checked by the Goose compiler.
var effects_mode:              bool = false;
var effects_support_namespace: Text = Text {};
var in_effect_apply:           bool = false;
fn effect_requires_owned_body() -> bool {
    for declaration in declarations {
        if declaration.kind != EFFECT { continue; }
        var statement = declaration.body.head;
        while statement >= 0 {
            let kind = nodes[edges[statement].value].kind;
            if kind == EFFECT_LET || kind == EFFECT_CLEANUP { return true; }
            statement = edges[statement].next;
        }
    }
    return false;
}
var async_program_namespace: Text = Text {};
const ASYNC_SIGNAL:              i32 = 8;
const CALL:                      i32 = 27; const UPDATE: i32 = 28; const UPDATE_FIELD: i32 = 29; const UPDATE_OP: i32 = 30; const REFRESH: i32 = 31; const RESET_ACTION: i32 = 4;
const SERVER_ACTION_INSTRUCTION: i32 = 70;
const RETURN_FLUSH_INSTRUCTION:  i32 = 71;
// Checked ref action: empty code selects focus; "blur" selects blur.
const REF_FOCUS_INSTRUCTION: i32 = 72;
// A pure returning component callback is lowered at its call site.  It is an
// expression node rather than an escaping Goose function value.
const RETURN:      i32 = 71;
const RECORD_BASE: i32 = 100; const LIST_BASE: i32 = 1000; const LIST_CAPACITY: i64 = 8;
fn type_name(typ: i32) -> Text {
    if typ == REF_TYPE { return store("HTMLElement"); }
    if typ >= ENUM_BASE { for item in imported_enums { if item.typ == typ { return item.name; } } return store("i64"); }
    if typ >= LIST_BASE { return cat(store("List_"), records[typ - LIST_BASE].name); }
    if typ >= RECORD_BASE { return cat(store("Record_"), records[typ - RECORD_BASE].name); }
    return store(if typ == INT_TYPE { "i64" } else if typ == BOOL_TYPE { "bool" } else if typ == CHILDREN_TYPE { "Children" } else if typ == CALLBACK_TYPE { "fn(?)" } else if typ == EVENT_TYPE { "event" } else if typ == EVENT_TARGET_TYPE { "event.currentTarget" } else if typ == FAILURE_INFO_TYPE { "FailureInfo" } else if typ == RESET_TYPE { "fn()" } else if typ == REQUEST_CONTEXT_TYPE { "RequestContext" } else { "string" });
}
struct List { head: i64 = -1, tail: i64 = -1, count: i64 = 0 }
struct Edge { value: i64, next: i64 = -1 }
var edges: Edge[>..] = [];
fn append(list: List&, value: i64) {
    let index = edges.len; edges.push(Edge { value: value });
    if list.tail >= 0 { edges[list.tail].next = index; } else { list.head = index; }
    list.tail = index; list.count++;
}
struct Node {
    kind:          i32  = 0, text: Text = Text {}, aux: Text = Text {}, a: i64 = -1, b: i64 = -1, c: i64 = -1,
    list:          List = List {}, attrs: List = List {}, flag: bool = false, pos: i64 = -1,
    file:          Text = Text {}, source_text: Text = Text {}, member_name_pos: i64 = -1, member_name_end: i64 = -1,
    type_name_pos: i64  = -1, type_name_end: i64 = -1, resolved_member: i64 = -1, resolved_declaration: i64 = -1, resolved_context: i64 = -1,
}
struct ColocatedStyle {
    file:  Text, source_text: Text,
    start: i64, content_start: i64, content_end: i64, end: i64,
}
var colocated_css_mode = false;
var colocated_styles: ColocatedStyle[>..] = [];

// Raw file digests still describe the authored source in the dependency
// manifest. The render signature excludes only the parsed stylesheet span.
fn append_render_source(out: u8[>..]&, file: const u8[:], bytes: const u8[:], include_length: bool) {
    if colocated_css_mode {
        for style in colocated_styles {
            if view(style.file) != file { continue; }
            if view(style.source_text) != bytes { fail("component source changed during stylesheet extraction", style.start); }
            var start = style.start; var end = style.end;
            // A standalone style declaration owns its indentation and line
            // ending, so adding or removing it leaves the render bytes stable.
            while start > 0 && (bytes[start - 1] == ' ' || bytes[start - 1] == '\t') { start--; }
            while end < bytes.len && (bytes[end] == ' ' || bytes[end] == '\t') { end++; }
            if (start == 0 || bytes[start - 1] == '\n') && (end == bytes.len || bytes[end] == '\n') {
                if end < bytes.len { end++; }
            } else {
                start = style.start; end = style.end;
            }
            if include_length { format(out, bytes.len - (end - start), ":"); }
            out.append(bytes[..start]);
            out.append(bytes[end..]);
            return;
        }
    }
    if include_length { format(out, bytes.len, ":"); }
    out.append(bytes);
}
var nodes: Node[>..] = [];
fn node(n: Node) -> i64 {
    if n.file.len == 0 { n.file = parse_file; n.source_text = parse_source; }
    let id = nodes.len; nodes.push(n); return id;
}
fn error_node(t: Text, n: const Node&) {
    if n.file.len > 0 && n.source_text.len > 0 {
        filename.clear(); filename.append(view(n.file)); source.clear(); source.append(view(n.source_text));
    }
    error(t, n.pos);
}
struct Decl { kind: i32, name: Text, setter: Text = Text {}, param_type: i32 = INT_TYPE, expression: i64, body: List = List {}, name_pos: i64 = -1, resolved_type: i32 = -1 }
var declarations: Decl[>..] = [];
struct Component { name: Text, props: List, declarations: List, callbacks: List = List {}, context: List = List {}, tree: i64, origin_file: Text = Text {}, name_pos: i64 = -1 }
struct CallbackDecl { name: Text, param: Text, param_type: i32 = INT_TYPE, body: List }
struct ResourceOperation { module: Text = Text {}, name: Text = Text {}, parameter: Text = Text {}, result: Text = Text {} }
struct ResourceContract { name: Text = Text {}, issuer: ResourceOperation = ResourceOperation {}, inspect: ResourceOperation = ResourceOperation {}, consume: ResourceOperation = ResourceOperation {}, cleanup: ResourceOperation = ResourceOperation {} }
var resource_contracts: ResourceContract[>..] = [];
// Contracts are declarations; this records the actual synchronous issuer
// acquisitions in source evaluation order. Unused adapter declarations do not
// acquire anything, and each contract is currently limited to one acquisition
// per generated page until per-instance ownership is implemented.
var resource_acquisitions:       i32[>..]       = [];
var resource_acquisition_fields: i32[>..]       = [];
var resource_adapter_aliases:    Text[>..]      = [];
var resource_adapter_owners:     Text[>..]      = [];
var components:                  Component[>..] = [];
struct RecordType { name: Text, fields: List, origin_file: Text = Text {}, name_pos: i64 = -1 }
struct KeyFunction { name: Text, param: Text, record: i32, expression: i64, result: i32 = INT_TYPE }
var records:       RecordType[>..]  = [];
var key_functions: KeyFunction[>..] = [];
fn record_index(name: Text) -> i32 {
    for r, i in records { if same(r.name, name) { return i as i32; } }
    return -1;
}
fn record_member(typ: i32, name: Text, source_id: i64 = -1) -> i64 {
    if typ < RECORD_BASE || typ >= LIST_BASE {
        let message = cat(store("field access requires a record; received "), type_name(typ));
        if source_id >= 0 { var origin = nodes[source_id]; if origin.member_name_pos >= 0 { origin.pos = origin.member_name_pos; } error_node(message, origin); }
        error(message);
    }
    var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 { let id = edges[p].value; if same(nodes[id].text, name) { if source_id >= 0 && source_id < nodes.len && nodes[source_id].kind == MEMBER { nodes[source_id].resolved_member = id; } return id; } p = edges[p].next; }
    let record = records[typ - RECORD_BASE];
    var record_name = record.name;
    for imported in imported_records { if imported.typ == typ { record_name = imported.name; break; } }
    var message = cat(store("unknown record field "), record_name, store("."), name, store("; available fields: "));
    p = record.fields.head;
    while p >= 0 { message = cat(message, nodes[edges[p].value].text); p = edges[p].next; if p >= 0 { message = cat(message, store(", ")); } }
    if record.fields.count == 0 { message = cat(message, store("(none)")); }
    if source_id >= 0 { var origin = nodes[source_id]; if origin.member_name_pos >= 0 { origin.pos = origin.member_name_pos; } error_node(message, origin); }
    error(message); return -1;
}
fn unknown_enum_member(typ: i32, n: const Node&) {
    let declaration = imported_enums[typ - ENUM_BASE];
    var message = cat(store("unknown fieldless enum member "), declaration.name, store("."), n.text, store("; available members: "));
    var cursor = declaration.members.head;
    while cursor >= 0 { message = cat(message, imported_members[edges[cursor].value].name); cursor = edges[cursor].next; if cursor >= 0 { message = cat(message, store(", ")); } }
    if declaration.members.count == 0 { message = cat(message, store("(none)")); }
    var origin = n; if n.member_name_pos >= 0 { origin.pos = n.member_name_pos; } error_node(message, origin);
}
// Bounded direct-leaf token shared by lowering and emission. Composite members
// deliberately return zero so callers retain conservative whole-record deps.
fn record_member_mask(typ: i32, name: Text) -> u64 {
    return record_path_mask(typ, name);
}
fn record_path_mask(root_typ: i32, path: Text) -> u64 {
    if root_typ < RECORD_BASE || root_typ >= LIST_BASE || path.len == 0 { return 0; }
    let key = cat(number(root_typ), store(":"), path);
    for prior, i in leaf_path_keys { if same(prior, key) { return leaf_bit(i); } }
    if leaf_path_keys.len >= 64 { return 0; }
    leaf_path_keys.push(key); return leaf_bit(leaf_path_keys.len - 1);
}
fn record_path_lookup(root_typ: i32, path: Text) -> u64 {
    if root_typ < RECORD_BASE || root_typ >= LIST_BASE || path.len == 0 { return 0; }
    let key = cat(number(root_typ), store(":"), path);
    for prior, i in leaf_path_keys { if same(prior, key) { return leaf_bit(i); } }
    return 0;
}
fn component_index(name: Text) -> i64 {
    for c, i in components { if same(c.name, name) { return i; } }
    return -1;
}
