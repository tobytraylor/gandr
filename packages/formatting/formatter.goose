// GSX layout in Goose. Like upstream format.h, retain tokens/comments and verify
// the result; GSX additionally treats template text and literals as data.
namespace gsx_format;
import std;
import text from "../runtime/tasks/third_party/goose_text";
import os;
import common from "../compiler";
const TOKEN: i32 = 1; const LITERAL: i32 = 2; const COMMENT: i32 = 3;
const GROUP: i32 = 4; const ELEMENT: i32 = 5; const TEXT: i32 = 6; const ATTRIBUTE: i32 = 7; const FRAGMENT: i32 = 8;
const STYLE: i32 = 9;
const LIMIT: i64 = 8 * 1024 * 1024;
struct Node {
    kind:  i32, text: gs::Text = gs::Text {}, gap: gs::Text = gs::Text {}, ending: gs::Text = gs::Text {},
    name:  gs::Text            = gs::Text {}, children: gs::List = gs::List {}, attrs: gs::List = gs::List {},
    value: i64                 = -1, pos: i64 = 0, end: i64 = 0, close: u8 = 0, flag: bool = false,
}
var nodes:    Node[>..] = [];
var position: i64       = 0;
var eol = gs::Text {};
fn bad(message: const u8[:], at: i64 = -1) {
    var line: i64 = 1; var column: i64 = 1;
    if at >= 0 { for c, i in gs::source { if i >= at { break; } if c == '\n' { line++; column = 1; } else if (c & 0xc0) != 0x80 { column++; } } }
    var out: u8[>..] = []; format(out, gs::filename, ":", line, ":", column, ": ", message, "\n"); write_stderr(out); exit(2);
}
fn add(n: Node) -> i64 { if nodes.len >= 1000000 { bad("formatter token limit exceeded", position); } let i = nodes.len; nodes.push(n); return i; }
fn starts(bytes: const u8[:]) -> bool { position + bytes.len <= gs::source.len && gs::source[position..position + bytes.len] == bytes }
fn whitespace() -> gs::Text {
    let start = position;
    while position < gs::source.len { let n = gs::space_width(position); if n == 0 { break; } position += n; }
    return gs::store(gs::source[start..position]);
}
fn breaks(t: gs::Text) -> i64 {
    let bytes = gs::view(t); var count: i64 = 0;
    for c, i in bytes { if c == '\n' || (c == '\r' && (i + 1 == bytes.len || bytes[i + 1] != '\n')) { count++; } }
    return min(count, 2);
}
fn tag_char(c: u8) -> bool { gs::name_char(c) || c == '-' || c == ':' || c == '.' }
fn name() -> gs::Text {
    let start = position;
    if position >= gs::source.len || !gs::name_start(gs::source[position]) { bad("expected a named GSX tag or attribute", position); }
    position++; while position < gs::source.len && tag_char(gs::source[position]) { position++; }
    return gs::store(gs::source[start..position]);
}
fn quoted() -> i64 {
    let start = position; let quote = gs::source[position];
    if starts("\"\"\"") {
        position += 3; while position < gs::source.len && !starts("\"\"\"") { position++; }
        if !starts("\"\"\"") { bad("unterminated raw string", start); } position += 3;
    } else {
        position++; var closed = false;
        while position < gs::source.len {
            let c = gs::source[position]; position++;
            if c == '\\' { if position < gs::source.len { position++; } }
            else if c == quote { closed = true; break; }
        }
        if !closed { bad("unterminated quoted literal", start); }
    }
    return add(Node { kind: LITERAL, text: gs::store(gs::source[start..position]), pos: start });
}
fn comment() -> i64 {
    let start = position; let line = starts("//"); position += 2;
    if line { while position < gs::source.len && gs::source[position] != '\n' && gs::source[position] != '\r' { position++; } }
    else {
        var nesting: i64 = 1;
        while position < gs::source.len && nesting > 0 {
            if starts("/*") { nesting++; if nesting > 256 { bad("comment nesting exceeds 256", start); } position += 2; }
            else if starts("*/") { nesting--; position += 2; } else { position++; }
        }
        if nesting != 0 { bad("unterminated block comment", start); }
    }
    return add(Node { kind: COMMENT, text: gs::store(gs::source[start..position]), pos: start, flag: line });
}
// Scan a top-level style element as one opaque node. CSS strings, comments and
// escapes can contain closing-tag lookalikes; only an unquoted, uncommented
// </style> ends the block. The raw span is retained byte-for-byte.
fn style_block() -> i64 {
    let start = position;
    let close = gs::css_style_end(gs::source, position + 7);
    if close < 0 { bad("unterminated style block", start); }
    position = close + 8; return add(Node { kind: STYLE, text: gs::store(gs::source[start..position]), pos: start });
}
fn atom() -> i64 {
    let start = position; let c = gs::source[position];
    if gs::name_start(c) || c >= 128 { position++; while position < gs::source.len && (gs::name_char(gs::source[position]) || gs::source[position] >= 128) { position++; } }
    else if c >= '0' && c <= '9' {
        position++;
        while position < gs::source.len {
            let b = gs::source[position];
            if gs::name_char(b) { position++; }
            else if b == '.' && position + 1 < gs::source.len && gs::source[position + 1] >= '0' && gs::source[position + 1] <= '9' { position++; }
            else if (b == '+' || b == '-') && (gs::source[position - 1] == 'e' || gs::source[position - 1] == 'E') { position++; }
            else { break; }
        }
    } else {
        var matched = false;
        for op in ["<<=", ">>=", "...", "::", "=>", "->", "==", "!=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "++", "--", "&&", "||", "<<", ">>", "..", "&=", "|=", "^="] {
            if starts(op) { position += op.len; matched = true; break; }
        }
        if !matched { position++; }
    }
    return add(Node { kind: TOKEN, text: gs::store(gs::source[start..position]), pos: start });
}
fn begins_expression(previous: i64) -> bool {
    if previous < 0 { return true; } let n = nodes[previous]; if n.kind != TOKEN { return false; }
    for t in ["return", "=", "=>", ",", ":", "?", "(", "[", "{", ";", "await", "+", "-", "*", "/", "%", "!", "&&", "||", "==", "!=", "<=", ">=", "<", ">"] { if gs::eq(n.text, t) { return true; } }
    return false;
}
recursive fn sequence(close: u8, depth: i64 = 0) -> gs::List, gs::Text {
    if depth > 256 { bad("formatter nesting exceeds 256", position); }
    var children = gs::List {}; var previous: i64 = -1;
    loop {
        let gap = whitespace();
        if position >= gs::source.len { if close != 0 { bad("unclosed code delimiter", position); } return children, gap; }
        let c = gs::source[position];
        if c == ')' || c == ']' || c == '}' {
            if c != close { bad("mismatched code delimiter", position); } position++; return children, gap;
        }
        var id: i64 = -1;
        if c == '"' || c == 39 { id = quoted(); }
        else if starts("//") || starts("/*") { id = comment(); }
        else if c == '(' || c == '[' || c == '{' { id = group(depth + 1); }
        else if depth == 0 && starts("<style>") { id = style_block(); }
        else if c == '<' && position + 1 < gs::source.len && ((gs::name_start(gs::source[position + 1])) || (gs::source[position + 1] == '>')) && begins_expression(previous) { id = if gs::source[position + 1] == '>' { fragment(depth + 1) } else { element(depth + 1) }; }
        else { id = atom(); }
        nodes[id].gap = gap;
        if nodes[id].kind == TOKEN && (gs::eq(nodes[id].text, "-") || gs::eq(nodes[id].text, "+") || gs::eq(nodes[id].text, "!")) && begins_expression(previous) { nodes[id].flag = true; }
        gs::append(children, id);
        if nodes[id].kind != COMMENT { previous = id; }
    }
}
recursive fn fragment(depth: i64) -> i64 {
    if depth > 256 { bad("formatter nesting exceeds 256", position); }
    let start = position; position += 2; var n = Node { kind: FRAGMENT, pos: start };
    loop {
        if position >= gs::source.len { bad("unclosed fragment", start); }
        if starts("</>") { position += 3; return add(n); }
        if starts("<!--") { let first = position; position += 4; while position < gs::source.len && !starts("-->") { position++; } if !starts("-->") { bad("unclosed markup comment", first); } position += 3; gs::append(n.children, add(Node { kind: COMMENT, text: gs::store(gs::source[first..position]), pos: first })); }
        else if starts("<>") { gs::append(n.children, fragment(depth + 1)); }
        else if gs::source[position] == '<' { gs::append(n.children, element(depth + 1)); }
        else if gs::source[position] == '{' { let id = group(depth + 1); nodes[id].flag = true; gs::append(n.children, id); }
        else { let first = position; while position < gs::source.len && gs::source[position] != '<' && gs::source[position] != '{' { position++; } gs::append(n.children, add(Node { kind: TEXT, text: gs::store(gs::source[first..position]), pos: first })); }
    }
}
recursive fn group(depth: i64) -> i64 {
    let start = position; let open = gs::source[position]; position++;
    let close: u8 = if open == '(' { ')' } else if open == '[' { ']' } else { '}' };
    let children, ending = sequence(close, depth);
    return add(Node { kind: GROUP, text: gs::store(gs::source[start..start + 1]), ending: ending, children: children, pos: start, end: position, close: close });
}
recursive fn element(depth: i64) -> i64 {
    if depth > 256 { bad("formatter nesting exceeds 256", position); }
    let start = position; position++; let tag = name(); var n = Node { kind: ELEMENT, name: tag, pos: start };
    loop {
        let gap = whitespace();
        if starts("/>") { position += 2; n.flag = true; n.end = position; return add(n); }
        if starts(">") { position++; break; }
        if position >= gs::source.len { bad("unclosed opening tag", start); }
        var attr = Node { kind: ATTRIBUTE, gap: gap, name: name(), pos: position }; whitespace();
        if starts("=") {
            position++; whitespace();
            if position >= gs::source.len { bad("missing attribute value", position); }
            let c = gs::source[position];
            if c == '"' || c == 39 { attr.value = quoted(); }
            else if c == '{' { attr.value = group(depth + 1); nodes[attr.value].flag = true; }
            else { bad("attribute values require a quoted literal or {...}", position); }
        }
        gs::append(n.attrs, add(attr));
    }
    loop {
        if position >= gs::source.len { bad("unclosed GSX element", start); }
        if starts("</") {
            position += 2; let closing = name(); whitespace();
            if !gs::same(tag, closing) { bad("mismatched closing tag", position); }
            if !starts(">") { bad("expected > after closing tag", position); } position++; n.end = position; return add(n);
        }
        if starts("<!--") {
            let first = position; position += 4; while position < gs::source.len && !starts("-->") { position++; }
            if !starts("-->") { bad("unclosed markup comment", first); } position += 3;
            gs::append(n.children, add(Node { kind: COMMENT, text: gs::store(gs::source[first..position]), pos: first }));
        } else if gs::source[position] == '<' { gs::append(n.children, element(depth + 1)); }
        else if gs::source[position] == '{' { let id = group(depth + 1); nodes[id].flag = true; gs::append(n.children, id); }
        else {
            let first = position;
            while position < gs::source.len && gs::source[position] != '<' && gs::source[position] != '{' { position++; }
            gs::append(n.children, add(Node { kind: TEXT, text: gs::store(gs::source[first..position]), pos: first }));
        }
    }
}
fn normalized(t: gs::Text) -> gs::Text {
    // Exactly the compiler's normalized_text rule, including leading/trailing space.
    let saved = position; let mark = gs::source.len; gs::source.append(gs::view(t));
    var out: u8[>..] = []; var space = false; var nonempty = false; var i = mark;
    while i < gs::source.len {
        let width = gs::space_width(i);
        if width > 0 { if !space { out.push(' '); } space = true; i += width; }
        else { out.push(gs::source[i]); nonempty = true; space = false; i++; }
    }
    gs::source.resize(mark); position = saved;
    return if nonempty { gs::store(out) } else { gs::Text {} };
}
recursive fn signature(list: gs::List, out: u8[>..]&) {
    var p = list.head;
    while p >= 0 {
        let n = nodes[gs::edges[p].value]; p = gs::edges[p].next;
        let text = if n.kind == TEXT { normalized(n.text) } else { n.text };
        if n.kind == TEXT && text.len == 0 { continue; }
        format(out, n.kind, ":", text.len, ":", gs::view(text), ":", n.name.len, ":", gs::view(n.name), ":", n.flag, ":", n.close, "[");
        if n.value >= 0 { var one = gs::List {}; gs::append(one, n.value); signature(one, out); }
        signature(n.attrs, out); signature(n.children, out); out.push(']');
    }
}
struct Writer { line: i64 = 0, protected: i64 = 0, width: i64 = 4, print_width: i64 = 80, tabs: bool = false, conservative: bool = false, bytes: u8[>..] = [] }
fn columns(bytes: const u8[:], tab_width: i64) -> i64 {
    var count: i64 = 0;
    for c in bytes {
        if c == '\t' { count += tab_width - count % tab_width; }
        else if (c & 0xc0) != 0x80 { count++; }
    }
    return count;
}
fn column(w: const Writer&) -> i64 { columns(w.bytes[w.line..], w.width) }
fn raw(w: Writer&, bytes: const u8[:]) {
    if w.bytes.len + bytes.len > 32 * 1024 * 1024 { bad("formatted output exceeds 32 MiB"); }
    for c in bytes { w.bytes.push(c); if c == '\n' || c == '\r' { w.line = w.bytes.len; } }
}
fn blank(w: const Writer&) -> bool { for c in w.bytes[w.line..] { if c != ' ' && c != '\t' { return false; } } return true; }
fn indent(w: Writer&, depth: i64) {
    if !blank(w) { return; } w.bytes.resize(w.line);
    for i in depth { if w.tabs { raw(w, "\t"); } else { for j in w.width { raw(w, " "); } } }
}
fn newline(w: Writer&, count: i64 = 1) {
    while w.bytes.len > w.line && w.bytes.len > w.protected && (w.bytes[w.bytes.len - 1] == ' ' || w.bytes[w.bytes.len - 1] == '\t') { w.bytes.resize(w.bytes.len - 1); }
    if w.bytes.len == 0 { return; }
    var trailing: i64 = 0; var i = w.bytes.len;
    while i > 0 {
        if w.bytes[i - 1] == '\n' { trailing++; i--; if i > 0 && w.bytes[i - 1] == '\r' { i--; } }
        else if w.bytes[i - 1] == '\r' { trailing++; i--; } else { break; }
    }
    for unused in max(0, count - trailing) { raw(w, gs::view(eol)); }
}
fn put(w: Writer&, bytes: const u8[:], depth: i64) { indent(w, depth); raw(w, bytes); }
fn markup_text(w: Writer&, text: gs::Text, depth: i64) {
    // Reindent existing text lines without adding spaces at inline boundaries.
    let bytes = gs::view(text); var i: i64 = 0;
    while i < bytes.len {
        if blank(w) {
            while i < bytes.len && (bytes[i] == ' ' || bytes[i] == '\t') { i++; }
            if i == bytes.len { return; }
            if bytes[i] != '\r' && bytes[i] != '\n' { indent(w, depth); }
        }
        let start = i;
        while i < bytes.len && bytes[i] != '\r' && bytes[i] != '\n' { i++; }
        raw(w, bytes[start..i]);
        if i < bytes.len {
            let first = i; i++;
            if bytes[first] == '\r' && i < bytes.len && bytes[i] == '\n' { i++; }
            raw(w, bytes[first..i]);
        }
    }
}
fn surface(id: i64) -> gs::Text {
    let n = nodes[id]; if n.kind == GROUP { var out: u8[>..] = []; out.push(n.close); return gs::store(out); } return n.text;
}
fn spacing(previous: i64, current: i64) -> bool {
    let a = surface(previous); let n = nodes[current]; let b = n.text;
    if nodes[previous].kind == COMMENT || n.kind == COMMENT { return true; }
    if nodes[previous].kind == TOKEN && nodes[previous].flag { return gs::same(a, b) && (gs::eq(a, "-") || gs::eq(a, "+")); }
    // Preserve ambiguous native type/generic/postfix spacing; this is not a type checker.
    for t in ["<", ">", "<<", ">>", "&", "?", "..", "..."] { if gs::eq(a, t) || gs::eq(b, t) { return n.gap.len > 0; } }
    for t in [")", "]", ",", ";", ".", "::", "++", "--", ":"] { if gs::eq(b, t) { return false; } }
    for t in ["(", "[", ".", "::", "!"] { if gs::eq(a, t) { return false; } }
    if n.kind == GROUP && gs::eq(n.text, "(") {
        for t in ["return", "if", "while", "for", "switch", "match"] { if gs::eq(a, t) { return true; } }
        return false;
    }
    if n.kind == GROUP && gs::eq(n.text, "[") { return gs::eq(a, "=") || gs::eq(a, "return"); }
    return true;
}
recursive fn has_element(list: gs::List) -> bool {
    var p = list.head;
    while p >= 0 { let n = nodes[gs::edges[p].value]; if n.kind == ELEMENT || n.kind == FRAGMENT || has_element(n.children) { return true; } p = gs::edges[p].next; }
    return false;
}
recursive fn has_text(list: gs::List) -> bool {
    var p = list.head; while p >= 0 { let n = nodes[gs::edges[p].value]; if n.kind == TEXT && normalized(n.text).len > 0 { return true; } p = gs::edges[p].next; } return false;
}
recursive fn flat_list_width(list: gs::List, tab_width: i64) -> i64 {
    var result: i64 = 0; var previous: i64 = -1; var p = list.head;
    while p >= 0 {
        let id = gs::edges[p].value; p = gs::edges[p].next;
        if previous >= 0 && spacing(previous, id) { result++; }
        result += flat_width(id, tab_width); previous = id;
    }
    return result;
}
recursive fn flat_width(id: i64, tab_width: i64) -> i64 {
    let n = nodes[id];
    if n.kind == FRAGMENT { return flat_list_width(n.children, tab_width); }
    if n.kind == GROUP { return 2 + flat_list_width(n.children, tab_width) + (if gs::eq(n.text, "{") && !n.flag && n.children.count > 0 { 2 } else { 0 }); }
    if n.kind != ELEMENT { return columns(gs::view(if n.kind == TEXT { normalized(n.text) } else { n.text }), tab_width); }
    var result = 2 + columns(gs::view(n.name), tab_width); var p = n.attrs.head;
    while p >= 0 {
        let a = nodes[gs::edges[p].value]; p = gs::edges[p].next;
        result += 1 + columns(gs::view(a.name), tab_width);
        if a.value >= 0 { result += 1 + flat_width(a.value, tab_width); }
    }
    if n.flag { return result + 2; }
    result += 3 + columns(gs::view(n.name), tab_width); p = n.children.head;
    while p >= 0 { result += flat_width(gs::edges[p].value, tab_width); p = gs::edges[p].next; }
    return result;
}
recursive fn code(w: Writer&, list: gs::List, depth: i64, wrapped: bool = false) -> i64 {
    var previous: i64 = -1; var p = list.head;
    while p >= 0 {
        let id = gs::edges[p].value; let n = nodes[id]; p = gs::edges[p].next;
        if (n.kind == ELEMENT || n.kind == FRAGMENT) && previous >= 0 && nodes[previous].kind == TOKEN && gs::eq(nodes[previous].text, "return") && p >= 0 {
            let terminator = gs::edges[p].value;
            let end = nodes[terminator];
            if n.kind == FRAGMENT && end.kind == TOKEN && gs::eq(end.text, ";") {
                raw(w, " "); fragment_markup(w, id, depth); raw(w, ";");
                previous = terminator; p = gs::edges[p].next; continue;
            }
            if end.kind == TOKEN && gs::eq(end.text, ";") && column(w) + flat_width(id, w.width) + 2 <= w.print_width {
                let start = w.bytes.len; let line = w.line; let protected = w.protected;
                raw(w, " "); markup(w, id, depth);
                if w.line == line {
                    raw(w, ";"); previous = terminator; p = gs::edges[p].next; continue;
                }
                w.bytes.resize(start); w.line = line; w.protected = protected;
            }
        }
        let lines = breaks(n.gap);
        var continuation = false;
        if n.kind == TOKEN && !n.flag {
            var binary = false;
            for op in ["+", "-", "*", "/", "%", "&&", "||", "==", "!="] {
                if gs::eq(n.text, op) { binary = true; }
            }
            if binary && (lines > 0 || (p >= 0 && column(w) + 2 + n.text.len + flat_width(gs::edges[p].value, w.width) > w.print_width)) { continuation = true; }
        }
        if lines > 0 { newline(w, lines); }
        else if continuation { newline(w); }
        else if wrapped && previous >= 0 && nodes[previous].kind == TOKEN && (gs::eq(nodes[previous].text, ",") || gs::eq(nodes[previous].text, ";")) { newline(w); }
        else if previous >= 0 && nodes[previous].kind == COMMENT && nodes[previous].flag { newline(w); }
        else if previous >= 0 && (nodes[previous].kind == ELEMENT || nodes[previous].kind == STYLE) { newline(w); }
        else if previous >= 0 && !blank(w) && (if w.conservative { n.gap.len > 0 } else { spacing(previous, id) }) { raw(w, " "); }
        if n.kind == ELEMENT { newline(w); markup(w, id, depth); }
        else if n.kind == FRAGMENT { if previous < 0 || nodes[previous].kind != TOKEN || !gs::eq(nodes[previous].text, "return") { newline(w); } fragment_markup(w, id, depth); }
        else if n.kind == GROUP { code_group(w, id, depth); }
        else if n.kind == STYLE { newline(w); put(w, gs::view(n.text), depth); w.protected = w.bytes.len; }
        else { put(w, gs::view(n.text), if continuation { depth + 1 } else { depth }); if n.kind == COMMENT || n.kind == LITERAL { w.protected = w.bytes.len; } }
        previous = id;
    }
    return previous;
}
recursive fn code_group(w: Writer&, id: i64, depth: i64) {
    let n = nodes[id]; let first_line = w.line;
    let start_column = if blank(w) { depth * w.width } else { column(w) };
    let wrapped = n.children.count > 0 && start_column + flat_width(id, w.width) > w.print_width;
    put(w, gs::view(n.text), depth);
    if wrapped { newline(w); }
    else if gs::eq(n.text, "{") && !n.flag && n.children.count > 0 && breaks(nodes[gs::edges[n.children.head].value].gap) == 0 { raw(w, " "); }
    let child_depth = if n.flag && !wrapped && !has_element(n.children) { depth } else { depth + 1 };
    let last = code(w, n.children, child_depth, wrapped);
    if wrapped || breaks(n.ending) > 0 || (last >= 0 && (nodes[last].kind == ELEMENT || (nodes[last].kind == COMMENT && nodes[last].flag))) || (gs::eq(n.text, "{") && !n.flag && w.line != first_line) { newline(w, max(1, breaks(n.ending))); }
    else if last >= 0 && gs::eq(n.text, "{") && !n.flag { raw(w, " "); }
    var closing: u8[>..] = []; closing.push(n.close); put(w, closing, depth);
}
recursive fn markup(w: Writer&, id: i64, depth: i64) {
    let n = nodes[id];
    put(w, "<", depth); raw(w, gs::view(n.name));
    let opening_line = w.line;
    var multiline = false; var length = column(w) + 1; var p = n.attrs.head;
    while p >= 0 { let a = nodes[gs::edges[p].value]; if breaks(a.gap) > 0 { multiline = true; } length += columns(gs::view(a.name), w.width) + 1; if a.value >= 0 { let value = nodes[a.value]; length += 1 + flat_width(a.value, w.width); if value.kind == GROUP { if has_element(value.children) || breaks(gs::store(gs::source[value.pos..value.end])) > 0 { multiline = true; } } else if breaks(value.text) > 0 { multiline = true; } } p = gs::edges[p].next; }
    if length + (if n.flag { 2 } else { 0 }) > w.print_width { multiline = true; }
    // A lone attribute stays with its tag. Child text width must not turn a
    // short opening tag into an attribute block; expression values still lay
    // out their own multiline contents below.
    if n.attrs.count == 1 { multiline = false; }
    p = n.attrs.head;
    while p >= 0 {
        let a = nodes[gs::edges[p].value]; p = gs::edges[p].next;
        if multiline { newline(w); put(w, gs::view(a.name), depth + 1); } else { raw(w, " "); raw(w, gs::view(a.name)); }
        if a.value >= 0 {
            raw(w, "="); let value = nodes[a.value];
            if value.kind == GROUP { code_group(w, a.value, if multiline { depth + 1 } else { depth }); }
            else { raw(w, gs::view(value.text)); }
        }
    }
    if multiline { newline(w); indent(w, depth); }
    if n.flag { raw(w, if multiline { "/>" } else { " />" }); return; } raw(w, ">");
    var mixed = false; p = n.children.head;
    while p >= 0 { let child = nodes[gs::edges[p].value]; if child.kind == TEXT && normalized(child.text).len > 0 { mixed = true; } p = gs::edges[p].next; }
    let children_block = !mixed && has_element(n.children);
    let line_breaks = byte_set("\r\n");
    var last_child: i64 = -1; p = n.children.head;
    while p >= 0 {
        let child_id = gs::edges[p].value; let child = nodes[child_id]; p = gs::edges[p].next;
        if children_block && child.kind == TEXT && normalized(child.text).len == 0 { continue; }
        var can_break = false;
        if child.kind == ELEMENT && !blank(w) && last_child >= 0 {
            let previous = nodes[last_child];
            if previous.kind != TEXT { can_break = true; }
            else {
                let text = normalized(previous.text);
                can_break = text.len == 0 || gs::view(text)[text.len - 1] == ' ';
            }
        }
        let break_before = children_block || (can_break && (
            find_any(gs::source[child.pos..child.end], line_breaks) >= 0 ||
            column(w) + flat_width(child_id, w.width) + n.name.len + 3 > w.print_width ||
            (!has_text(child.children) && has_element(child.children))));
        last_child = child_id;
        if break_before { newline(w); }
        if child.kind == ELEMENT { markup(w, child_id, depth + 1); }
        else if child.kind == GROUP { code_group(w, child_id, if children_block { depth + 1 } else { depth }); }
        else if child.kind == COMMENT { put(w, gs::view(child.text), depth + 1); }
        else { markup_text(w, child.text, depth + 1); }
    }
    // Mixed text can wrap too. Align its closing tag when a newline adds only
    // an ignored whitespace node (or retains an existing trailing text space).
    // Never introduce a significant trailing space into nonempty text.
    var close_line = children_block;
    if (w.line != opening_line || column(w) + n.name.len + 3 > w.print_width) && last_child >= 0 {
        let last = nodes[last_child];
        if last.kind != TEXT { close_line = true; }
        else {
            let text = normalized(last.text);
            if text.len == 0 || gs::view(text)[text.len - 1] == ' ' { close_line = true; }
        }
    }
    if close_line { newline(w); } indent(w, depth); raw(w, "</"); raw(w, gs::view(n.name)); raw(w, ">");
}
recursive fn fragment_markup(w: Writer&, id: i64, depth: i64) {
    let n = nodes[id]; put(w, "<>", depth); var children_block = !has_text(n.children) && has_element(n.children); var p = n.children.head; var last: i64 = -1;
    while p >= 0 { let child_id = gs::edges[p].value; let child = nodes[child_id]; p = gs::edges[p].next;
        if child.kind == TEXT && normalized(child.text).len == 0 { continue; }
        if children_block { newline(w); }
        if child.kind == ELEMENT { markup(w, child_id, depth + 1); }
        else if child.kind == FRAGMENT { fragment_markup(w, child_id, depth + 1); }
        else if child.kind == GROUP { code_group(w, child_id, depth + 1); }
        else if child.kind == COMMENT { put(w, gs::view(child.text), depth + 1); }
        else { raw(w, gs::view(child.text)); }
        last = child_id;
    }
    if children_block { newline(w); indent(w, depth); } raw(w, "</>");
}
fn valid_utf8(bytes: const u8[:]) -> bool { return text::valid_utf8(bytes); }
fn load(input: const u8[:], path: const u8[:]) {
    gs::filename.clear(); gs::filename.append(path);
    if input.len > LIMIT { bad("input exceeds 8 MiB"); }
    gs::source.clear(); gs::source.append(input); if !valid_utf8(input) { bad("source must be valid UTF-8", 0); }
    position = 0; nodes.clear(); gs::edges.clear(); eol = gs::store("\n");
    for c, i in input { if c == '\n' { if i > 0 && input[i - 1] == '\r' { eol = gs::store("\r\n"); } break; } }
}
fn layout(input: const u8[:], path: const u8[:], width: i64, tabs: bool, print_width: i64, conservative: bool, out: u8[>..]&, sig: u8[>..]&) {
    load(input, path); let tree, ending = sequence(0); signature(tree, sig);
    var writer = Writer { width: width, tabs: tabs, print_width: print_width, conservative: conservative }; code(writer, tree, 0);
    while writer.bytes.len > writer.protected && (writer.bytes[writer.bytes.len - 1] == ' ' || writer.bytes[writer.bytes.len - 1] == '\t' || writer.bytes[writer.bytes.len - 1] == '\n' || writer.bytes[writer.bytes.len - 1] == '\r') { writer.bytes.resize(writer.bytes.len - 1); }
    if writer.bytes.len > 0 { writer.bytes.append(gs::view(eol)); } out.append(writer.bytes);
}
fn fingerprint(input: const u8[:], path: const u8[:], out: u8[>..]&) { load(input, path); let tree, ending = sequence(0); signature(tree, out); }
root struct Input { text: u8[>..] = [], path: u8[>..] = [] }
fn format_source(input: const u8[:], path: const u8[:], width: i64 = 4, tabs: bool = false, print_width: i64 = 80) -> u8[>..] {
    var original = Input {}; original.text.append(input); original.path.append(path);
    var result: u8[>..] = []; var before: u8[>..] = []; var after: u8[>..] = [];
    layout(original.text, original.path, width, tabs, print_width, false, result, before); fingerprint(result, original.path, after);
    if before != after {
        result.clear(); before.clear(); after.clear(); layout(original.text, original.path, width, tabs, print_width, true, result, before); fingerprint(result, original.path, after);
        if before != after { bad("formatting would change tokens or rendered text; source left unchanged"); }
    }
    var second: u8[>..] = []; var ignored: u8[>..] = [];
    layout(result, original.path, width, tabs, print_width, false, second, ignored); var second_signature: u8[>..] = []; fingerprint(second, original.path, second_signature);
    if second_signature != before { second.clear(); ignored.clear(); layout(result, original.path, width, tabs, print_width, true, second, ignored); }
    if result != second { bad("formatter layout is not stable; source left unchanged"); }
    return result;
}
