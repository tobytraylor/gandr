// Conservative structural CSS formatter. It never rewrites strings, comments,
// URLs, selectors or declaration values; it only normalizes block/declaration
// boundaries and indentation outside protected regions.
namespace css_format;
import std;
import os;

var source:       u8[>..] = [];
var path:         u8[>..] = [];
var position:     i64     = 0;
var indent_width: i64     = 2;
var use_tabs:     bool    = false;

fn fail(message: const u8[:], at: i64 = -1) {
    var line: i64 = 1; var column: i64 = 1;
    let end = if at < 0 { position } else { at };
    for c, i in source { if i >= end { break; } if c == '\n' { line++; column = 1; } else { column++; } }
    var out: u8[>..] = []; format(out, path, ":", line, ":", column, ": ", message, "\n"); write_stderr(out); exit(2);
}
fn space(c: u8) -> bool { return c == ' ' || c == '\t' || c == '\n' || c == '\r'; }
fn trim(out: u8[>..]&) { while out.len > 0 && (out[out.len - 1] == ' ' || out[out.len - 1] == '\t') { out.resize(out.len - 1); } }
fn line_start(out: const u8[:]) -> bool { return out.len == 0 || out[out.len - 1] == '\n'; }
fn newline(out: u8[>..]&) { trim(out); if out.len > 0 && out[out.len - 1] != '\n' { out.push('\n'); } }
fn put_indent(out: u8[>..]&, depth: i64) {
    if !line_start(out) { return; }
    if use_tabs { for i in depth { out.push('\t'); } }
    else { for i in depth { for j in indent_width { out.push(' '); } } }
}
fn last(out: const u8[:]) -> u8 { return if out.len == 0 { 0 } else { out[out.len - 1] }; }
fn quoted(out: u8[>..]&) {
    let start = position; let quote = source[position]; position++;
    while position < source.len {
        if source[position] == '\\' { position = min(position + 2, source.len); }
        else if source[position] == quote { position++; out.append(source[start..position]); return; }
        else { position++; }
    }
    fail("unterminated string", start);
}
fn comment(out: u8[>..]&) {
    let start = position; position += 2;
    while position + 1 < source.len && source[position..position + 2] != "*/" { position++; }
    if position + 1 >= source.len { fail("unterminated comment", start); }
    position += 2; out.append(source[start..position]);
}
fn raw_group(out: u8[>..]&, open: u8, close: u8) {
    let start = position; var depth: i64 = 0;
    while position < source.len {
        let c = source[position];
        if c == '"' || c == 39 { let q = c; position++; while position < source.len { if source[position] == '\\' { position = min(position + 2, source.len); } else if source[position] == q { position++; break; } else { position++; } } continue; }
        if position + 1 < source.len && source[position..position + 2] == "/*" { position += 2; while position + 1 < source.len && source[position..position + 2] != "*/" { position++; } if position + 1 >= source.len { fail("unterminated comment", start); } position += 2; continue; }
        if c == open { depth++; } else if c == close { depth--; if depth == 0 { position++; out.append(source[start..position]); return; } }
        position++;
    }
    fail("unbalanced delimiter", start);
}
fn selector_colon() -> bool {
    var i = position + 1; var paren: i64 = 0; var bracket: i64 = 0;
    while i < source.len {
        let c = source[i];
        if c == '"' || c == 39 { let q = c; i++; while i < source.len { if source[i] == '\\' { i += 2; } else if source[i] == q { i++; break; } else { i++; } } continue; }
        if i + 1 < source.len && source[i..i + 2] == "/*" { i += 2; while i + 1 < source.len && source[i..i + 2] != "*/" { i++; } i += 2; continue; }
        if c == '(' { paren++; } else if c == ')' && paren > 0 { paren--; }
        else if c == '[' { bracket++; } else if c == ']' && bracket > 0 { bracket--; }
        else if paren == 0 && bracket == 0 && (c == '{' || c == ';' || c == '}') { return c == '{'; }
        i++;
    }
    return false;
}
fn format_once(input: const u8[:], filename: const u8[:], width: i64 = 2, tabs: bool = false, print_width: i64 = 100) -> u8[>..] {
    source.clear(); source.append(input); path.clear(); path.append(filename); position = 0; indent_width = width; use_tabs = tabs;
    if width < 1 || width > 8 { fail("indent width must be 1..8", 0); }
    var out: u8[>..] = []; var pending = false; var depth: i64 = 0; var paren: i64 = 0; var bracket: i64 = 0;
    while position < source.len {
        let c = source[position];
        if space(c) { pending = true; position++; continue; }
        if position + 1 < source.len && source[position..position + 2] == "/*" {
            let had_pending = pending; pending = false; if had_pending && !line_start(out) && last(out) != ' ' { out.push(' '); } comment(out); var had_newline = false; var had_space = false;
            while position < source.len && space(source[position]) { if source[position] == '\n' || source[position] == '\r' { had_newline = true; } else { had_space = true; } position++; }
            if had_newline { newline(out); } else if had_space { out.push(' '); } else if had_pending && line_start(out) { put_indent(out, depth); }
            continue;
        }
        if c == '"' || c == 39 { if pending && !line_start(out) && last(out) != ' ' && last(out) != ':' { out.push(' '); } pending = false; quoted(out); continue; }
        if c == '{' && paren == 0 && bracket == 0 {
            trim(out); if last(out) != ' ' && !line_start(out) { out.push(' '); } out.push('{'); newline(out); depth++; pending = false; position++; continue;
        }
        if c == '}' && paren == 0 && bracket == 0 {
            if depth <= 0 { fail("unmatched closing brace", position); }
            newline(out); depth--; put_indent(out, depth); out.push('}'); pending = false; position++; if position >= source.len || source[position] != ';' { newline(out); } continue;
        }
        if c == ';' && paren == 0 && bracket == 0 { trim(out); out.push(';'); newline(out); pending = false; position++; continue; }
        if c == ':' && paren == 0 && bracket == 0 {
            let selector = selector_colon(); if selector { if pending && !line_start(out) && last(out) != ' ' { out.push(' '); } out.push(':'); } else { trim(out); out.push(':'); out.push(' '); } pending = false; position++; continue;
        }
        if c == '(' { if pending && !line_start(out) && last(out) != ' ' { out.push(' '); } raw_group(out, '(', ')'); pending = false; continue; }
        if c == '[' { if pending && !line_start(out) && last(out) != ' ' { out.push(' '); } raw_group(out, '[', ']'); pending = false; continue; }
        if c == '(' { paren++; } else if c == ')' && paren > 0 { paren--; }
        else if c == '[' { bracket++; } else if c == ']' && bracket > 0 { bracket--; }
        if pending && !line_start(out) && last(out) != ' ' && last(out) != '{' && last(out) != ':' && last(out) != ',' && last(out) != '(' && last(out) != '[' { out.push(' '); }
        if line_start(out) { put_indent(out, depth); }
        out.push(c); pending = false; position++;
    }
    if depth != 0 { fail("unbalanced braces", position); }
    trim(out); while out.len > 0 && (out[out.len - 1] == '\n' || out[out.len - 1] == '\r') { out.resize(out.len - 1); } if out.len > 0 { out.push('\n'); } return out;
}
fn format_source(input: const u8[:], filename: const u8[:], width: i64 = 2, tabs: bool = false, print_width: i64 = 100) -> u8[>..] {
    let result = format_once(input, filename, width, tabs, print_width); let second = format_once(result, filename, width, tabs, print_width);
    if result != second { fail("formatter is not idempotent; source left unchanged", 0); }
    return result;
}
