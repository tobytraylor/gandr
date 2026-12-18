namespace gs;
import std;
import text from "../runtime/tasks/third_party/goose_text";
import os;
import json;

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
struct ModuleImport { path: Text, owner: Text, alias: Text, ordinary: bool = false }
var module_imports:   ModuleImport[>..] = [];
var module_loaded:    Text[>..]         = [];
var module_hashes:    Text[>..]         = [];
var module_active:    Text[>..]         = [];
var module_signature: u8[>..]           = [];
var module_emit_root: Text              = Text {};
const ENUM_BASE: i32 = 2000;
struct ImportedEnumMember { name: Text, typ: i32, value: i64 }
struct ImportedEnum { name: Text, typ: i32, members: List }
struct ImportedFunction { name: Text, module: Text, params: i32[4] = [0; 4], arity: i32 = 0, result: i32 = INT_TYPE, foreign_result: Text = Text {}, adapter: Text = Text {} }
// Imported record text caps are compiler-local metadata. They are kept beside
// the imported record rather than in generic AST node slots so later lowering
// cannot accidentally interpret a capacity as an expression child.
struct ImportedRecord { name: Text, foreign: Text, typ: i32, text_caps: i32[8] = [0; 8] }
struct ImportedModule { alias: Text, path: Text }
var imported_modules:          ImportedModule[>..]     = [];
var imported_enums:            ImportedEnum[>..]       = [];
var imported_enum_names:       Text[>..]               = [];
var imported_enum_short_names: Text[>..]               = [];
var imported_members:          ImportedEnumMember[>..] = [];
var imported_functions:        ImportedFunction[>..]   = [];
var imported_records:          ImportedRecord[>..]     = [];
var imported_module_alias:     Text                    = Text {};
fn imported_record_text_cap(typ: i32, index: i64) -> i32 {
    for item in imported_records { if item.typ == typ && index >= 0 && index < 8 { return item.text_caps[index]; } }
    return 0;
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
// the framework.  Keep this mapping explicit: an unclassified diagnostic must
// never advertise a guide that might suggest an unsupported repair.
fn diagnostic_help_path() -> Text {
    if eq(diagnostic_code, "GSX001") { return store("docs/diagnostics/GSX001.md"); }
    if eq(diagnostic_code, "GSX002") { return store("docs/diagnostics/GSX002.md"); }
    if eq(diagnostic_code, "GANDR-R001") { return store("docs/diagnostics/GANDR-R001.md"); }
    if eq(diagnostic_code, "GANDR-R002") { return store("docs/diagnostics/GANDR-R002.md"); }
    if eq(diagnostic_code, "GANDR-R003") { return store("docs/diagnostics/GANDR-R003.md"); }
    return Text {};
}
fn fail(message: const u8[:], pos: i64 = -1) {
    var out: u8[>..] = [];
    if diagnostics_mode == 1 {
        out.append("{\"format\":1,\"severity\":\"error\",\"message\":"); json::format_string(out, message);
        out.append(",\"code\":");
        if diagnostic_code.len > 0 { json::format_string(out, view(diagnostic_code)); } else { out.append("null"); }
        let has_location = pos >= 0 && pos <= source.len;
        out.append(",\"location\":");
        if has_location { out.append("{\"file\":"); json::format_string(out, filename); out.append(",\"line\":");
            var line: i64 = 1; var column: i64 = 1;
            for i in min(pos, source.len) { if source[i] == '\n' { line++; column = 1; } else if (source[i] & 0xc0) != 0x80 { column++; } }
            format(out, line, ",\"column\":", column, ",\"columnUnit\":\"unicode-codepoint\"}");
        } else { out.append("null"); }
        // Keep the context to one authored source line.  The position and
        // source snapshot are already provenance-checked by the parser/AST;
        // when either is unavailable this field is deliberately null.
        out.append(",\"excerpt\":");
        if has_location {
            var line_start: i64 = pos;
            while line_start > 0 && source[line_start - 1] != '\n' { line_start--; }
            var line_end: i64 = pos;
            while line_end < source.len && source[line_end] != '\n' { line_end++; }
            // The source validator normally rejects malformed input first,
            // but a diagnostic may be emitted while loading another source
            // snapshot. Never pass invalid bytes to JSON string formatting.
            if text::valid_utf8(source[line_start..line_end]) {
                var caret: i64 = 1; var i: i64 = line_start;
                while i < min(pos, line_end) { if (source[i] & 0xc0) != 0x80 { caret++; } i++; }
                out.append("{\"text\":"); json::format_string(out, source[line_start..line_end]);
                format(out, ",\"caretColumn\":", caret, ",\"columnUnit\":\"unicode-codepoint\"}");
            } else { out.append("null"); }
        } else { out.append("null"); }
        if diagnostic_hint.len > 0 { out.append(",\"hint\":"); json::format_string(out, view(diagnostic_hint)); }
        let help_path = diagnostic_help_path();
        if help_path.len > 0 { out.append(",\"help\":{\"path\":"); json::format_string(out, view(help_path)); out.append("}"); }
        out.append("}\n"); write_stdout(out); exit(1);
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
const ELEMENT:     i32 = 12; const ATTR: i32 = 13; const TEXT: i32 = 14; const INTERPOLATION: i32 = 15; const FRAGMENT: i32 = 16;
const SIGNAL:      i32 = 1; const MEMO: i32 = 2; const PROP: i32 = 3; const SETTER: i32 = 4;
const INFERRED:    i32 = 5; const CONSTANT: i32 = 6; const CALLBACK: i32 = 7;
const INT_TYPE:    i32 = 1; const BOOL_TYPE: i32 = 2; const STRING_TYPE: i32 = 3;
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
const RECORD:        i32 = 22; const ARRAY: i32 = 23; const MEMBER: i32 = 24; const INDEX: i32 = 25; const ROW_BLOCK: i32 = 26;
const CLASS_MAP:     i32 = 27;
const ITEM:          i32 = 7;
// Experimental client collection profile; the bounded resumable backend remains separate.
var collection_mode: bool = false;
// Opt-in B234 output lowering. Metadata is captured during the authored GSX
// traversal; it is never reconstructed from html_code.
var stream_output_mode: bool = false;
const STREAM_TEXT:  i32 = 1; const STREAM_OPEN: i32 = 2; const STREAM_CLOSE: i32 = 3;
const STREAM_VALUE: i32 = 4; const STREAM_COMPONENT_OPEN: i32 = 5; const STREAM_COMPONENT_CLOSE: i32 = 6;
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
var actions_mode:    bool = false;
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
const CALL:                      i32 = 27; const UPDATE: i32 = 28; const UPDATE_FIELD: i32 = 29; const REFRESH: i32 = 31; const RESET_ACTION: i32 = 4;
const SERVER_ACTION_INSTRUCTION: i32 = 70;
const RECORD_BASE:               i32 = 100; const LIST_BASE: i32 = 1000; const LIST_CAPACITY: i64 = 8;
fn type_name(typ: i32) -> Text {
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
    kind: i32  = 0, text: Text = Text {}, aux: Text = Text {}, a: i64 = -1, b: i64 = -1, c: i64 = -1,
    list: List = List {}, attrs: List = List {}, flag: bool = false, pos: i64 = -1,
    file: Text = Text {}, source_text: Text = Text {},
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
struct Decl { kind: i32, name: Text, setter: Text = Text {}, param_type: i32 = INT_TYPE, expression: i64, body: List = List {} }
var declarations: Decl[>..] = [];
struct Component { name: Text, props: List, declarations: List, callbacks: List = List {}, tree: i64, origin_file: Text = Text {}, name_pos: i64 = -1 }
struct CallbackDecl { name: Text, param: Text, param_type: i32 = INT_TYPE, body: List }
var components: Component[>..] = [];
struct RecordType { name: Text, fields: List }
struct KeyFunction { name: Text, param: Text, record: i32, expression: i64 }
var records:       RecordType[>..]  = [];
var key_functions: KeyFunction[>..] = [];
fn record_index(name: Text) -> i32 {
    for r, i in records { if same(r.name, name) { return i as i32; } }
    return -1;
}
fn record_member(typ: i32, name: Text) -> i64 {
    if typ < RECORD_BASE || typ >= LIST_BASE { fail("field access requires a record"); }
    var p = records[typ - RECORD_BASE].fields.head;
    while p >= 0 { let id = edges[p].value; if same(nodes[id].text, name) { return id; } p = edges[p].next; }
    error(cat(store("unknown record field "), name)); return -1;
}
fn component_index(name: Text) -> i64 {
    for c, i in components { if same(c.name, name) { return i; } }
    return -1;
}
