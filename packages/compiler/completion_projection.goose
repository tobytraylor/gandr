// Completion projection keeps GSX declarations parseable while a component
// body is incomplete. It is deliberately lexical: semantic completion remains
// the responsibility of the normal compiler after this projection.
namespace completion_projection;
import std;
import common;

fn identifier(c: u8) -> bool {
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
        (c >= '0' && c <= '9') || c == '_';
}

fn quoted_end(source: const u8[:], start: i64) -> i64 {
    let quote = source[start]; var i = start + 1; var escaped = false;
    while i < source.len {
        let c = source[i];
        if escaped { escaped = false; i++; continue; }
        if c == '\\' { escaped = true; i++; continue; }
        if c == quote { return i + 1; }
        if c == '\n' || c == '\r' { return -1; }
        i++;
    }
    return -1;
}

fn line_comment_end(source: const u8[:], start: i64) -> i64 {
    var i = start + 2; while i < source.len && source[i] != '\n' { i++; }
    return i;
}

fn block_comment_end(source: const u8[:], start: i64) -> i64 {
    var i = start + 2; var depth: i64 = 1;
    while i + 1 < source.len {
        if source[i] == '/' && source[i + 1] == '*' { depth++; if depth > 256 { return -1; } i += 2; }
        else if source[i] == '*' && source[i + 1] == '/' { depth--; i += 2; if depth == 0 { return i; } }
        else { i++; }
    }
    return -1;
}

// Returns the opening body brace, -1 for a declaration ending in `;`, and -2
// for an incomplete signature. Parentheses and quoted/comment text are
// balanced here; commas/default values are never interpreted.
fn function_open(source: const u8[:], start: i64) -> i64 {
    var i = start + 2; var parens: i64 = 0;
    while i < source.len {
        let c = source[i];
        if c == '"' || c == '\'' { let next = quoted_end(source, i); if next < 0 { return -2; } i = next; continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '/' { i = line_comment_end(source, i); continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '*' { let next = block_comment_end(source, i); if next < 0 { return -2; } i = next; continue; }
        if c == '(' { parens++; }
        else if c == ')' { if parens == 0 { return -2; } parens--; }
        else if c == '{' && parens == 0 { return i; }
        else if c == ';' && parens == 0 { return -1; }
        i++;
    }
    return -2;
}

// Returns the matching body brace, or -1 when the body is incomplete at EOF.
fn body_end(source: const u8[:], opening: i64) -> i64 {
    var i = opening + 1; var depth: i64 = 1;
    while i < source.len {
        let c = source[i];
        if c == '"' || c == '\'' { let next = quoted_end(source, i); if next < 0 { return -1; } i = next; continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '/' { i = line_comment_end(source, i); continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '*' { let next = block_comment_end(source, i); if next < 0 { return -1; } i = next; continue; }
        if c == '{' { depth++; }
        else if c == '}' { depth--; if depth == 0 { return i; } }
        i++;
    }
    return -1;
}

// Return the ordinary named function whose closed body contains cursor. This
// is intentionally narrower than scope recovery: comments and strings are
// skipped, nested/overlapping bodies are rejected as ambiguous, and an
// incomplete body is never guessed as a containing component.
fn containing_function(source: const u8[:], cursor: i64, name: u8[>..]&) -> bool {
    name.clear(); if cursor < 0 || cursor > source.len { return false; }
    var found = 0; var found_name: u8[>..] = [];
    var i: i64 = 0;
    while i + 1 < source.len {
        if source[i] == '"' || source[i] == '\'' { let next = quoted_end(source, i); if next < 0 { return false; } i = next; continue; }
        if source[i] == '/' && source[i + 1] == '/' { i = line_comment_end(source, i); continue; }
        if source[i] == '/' && source[i + 1] == '*' { let next = block_comment_end(source, i); if next < 0 { return false; } i = next; continue; }
        if source[i] != 'f' || i + 1 >= source.len || source[i + 1] != 'n' ||
            (i > 0 && identifier(source[i - 1])) || (i + 2 < source.len && identifier(source[i + 2])) { i++; continue; }
        let opening = function_open(source, i); if opening < 0 { i += 2; continue; }
        let closing = body_end(source, opening); if closing < 0 { i = opening + 1; continue; }
        // A callback/block can shadow a component prop. Do not guess its
        // lexical owner until the LSP has a real scope resolver.
        if cursor > opening && cursor < closing {
            var scan = opening + 1;
            while scan + 1 < cursor {
                if source[scan] == '"' || source[scan] == '\'' { let next = quoted_end(source, scan); if next < 0 { return false; } scan = next; continue; }
                if source[scan] == '/' && source[scan + 1] == '/' { scan = line_comment_end(source, scan); continue; }
                if source[scan] == '/' && source[scan + 1] == '*' { let next = block_comment_end(source, scan); if next < 0 { return false; } scan = next; continue; }
                if source[scan] == '=' && source[scan + 1] == '>' { return false; }
                scan++;
            }
        }
        var at = i + 2; while at < opening && (source[at] == ' ' || source[at] == '\n' || source[at] == '\r' || source[at] == '\t') { at++; }
        let start = at; while at < opening && identifier(source[at]) { at++; }
        if at == start { i += 2; continue; }
        let name_end = at;
        while at < opening && (source[at] == ' ' || source[at] == '\n' || source[at] == '\r' || source[at] == '\t') { at++; }
        if at >= opening || (source[at] != '(' && source[at] != '<') { i += 2; continue; }
        if cursor > opening && cursor < closing {
            found++; if found == 1 { found_name.append(source[start..name_end]); }
        }
        i += 2;
    }
    if found != 1 { name.clear(); return false; }
    name.append(found_name); return true;
}

// Finds the one permitted top-level colocated style block.  The same lexical
// scan is used for masking and for query admission so the two paths cannot
// disagree about strings, comments, or function bodies.
fn colocated_style_span(source: const u8[:], start: i64&, end: i64&) -> bool {
    start = -1; end = -1; var i: i64 = 0; var depth: i64 = 0;
    while i < source.len {
        let c = source[i];
        if c == '"' || c == '\'' { let next = quoted_end(source, i); if next < 0 { return false; } i = next; continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '/' { i = line_comment_end(source, i); continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '*' { let next = block_comment_end(source, i); if next < 0 { return false; } i = next; continue; }
        if depth == 0 && i + 7 <= source.len && source[i..i + 7] == "<style>" {
            start = i; let close = gs::css_style_end(source, i + 7);
            if close < 0 { return true; }
            end = close + 8; return true;
        }
        if c == '{' { depth++; } else if c == '}' && depth > 0 { depth--; }
        i++;
    }
    return true;
}

fn inside_colocated_style(source: const u8[:], cursor: i64) -> bool {
    if cursor < 0 || cursor > source.len { return false; }
    var start: i64 = -1; var end: i64 = -1;
    if !colocated_style_span(source, start, end) || start < 0 { return false; }
    return cursor >= start && (end < 0 || cursor < end);
}

fn mask_colocated_style(source: const u8[:], out: u8[>..]&) -> bool {
    var start: i64 = -1; var end: i64 = -1;
    if !colocated_style_span(source, start, end) || start < 0 { return false; }
    // Keep the same authored byte offsets. LSP ranges use the original
    // document for their UTF-16 conversion.
    out.clear(); out.append(source);
    let finish = if end < 0 { source.len } else { end };
    for i in start..finish { if out[i] != '\n' && out[i] != '\r' { out[i] = ' '; } }
    return true;
}

fn project(source: const u8[:], out: u8[>..]&) -> bool {
    out.clear(); var i: i64 = 0; var copied: i64 = 0;
    while i < source.len {
        let c = source[i];
        if c == '"' || c == '\'' { let next = quoted_end(source, i); if next < 0 { out.clear(); return false; } i = next; continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '/' { i = line_comment_end(source, i); continue; }
        if c == '/' && i + 1 < source.len && source[i + 1] == '*' { let next = block_comment_end(source, i); if next < 0 { out.clear(); return false; } i = next; continue; }
        if c == 'f' && i + 1 < source.len && source[i + 1] == 'n' &&
            (i == 0 || !identifier(source[i - 1])) &&
            (i + 2 >= source.len || !identifier(source[i + 2])) {
            let opening = function_open(source, i);
            if opening == -2 { out.clear(); return false; }
            if opening >= 0 {
                out.append(source[copied..i]);
                out.append(source[i..opening]);
                out.append("{ return <></>; }");
                let closing = body_end(source, opening);
                if closing < 0 { return true; }
                i = closing + 1; copied = i; continue;
            }
        }
        i++;
    }
    out.append(source[copied..]); return true;
}
