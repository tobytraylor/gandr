// Conservative lexical context for GSX completion.  This module deliberately
// does not inspect declarations or infer types; semantic component metadata is
// supplied by the compiler/LSP layer after normal parsing.
namespace completion_context;
import std;
import completion_projection;

const NONE:                  i32 = 0;
const OPEN_TAG:              i32 = 1;
const CLOSE_TAG:             i32 = 2;
const ATTRIBUTE:             i32 = 3;
const FINISHED_OPEN:         i32 = 4;
const IMPORTED_MEMBER:       i32 = 5;
const IMPORTED_RECORD_FIELD: i32 = 6;
const LOCAL_RECORD_FIELD:    i32 = 7;
const ENUM_MEMBER:           i32 = 8;

struct Context {
    mode:          i32        = NONE,
    tag:           u8[..128]  = [],
    prefix:        u8[..128]  = [],
    used:          u8[..8192] = [],
    top:           u8[..128]  = [],
    fragment:      bool       = false,
    tag_start:     i64        = -1,
    replace_start: i64        = -1,
    replace_end:   i64        = -1,
    plain_text:    bool       = false,
    record:        u8[..128]  = [],
}

struct Open { name: u8[..128] = [], start: i64 = 0, fragment: bool = false, void: bool = false }

fn alpha(c: u8) -> bool { return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_' || c == ':'; }
fn name_char(c: u8) -> bool { return alpha(c) || (c >= '0' && c <= '9') || c == '-' || c == '.'; }
fn member_name_char(c: u8) -> bool { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_'; }
fn space(c: u8) -> bool { return c == ' ' || c == '\n' || c == '\r' || c == '\t'; }
fn void_tag(name: const u8[:]) -> bool { return name == "input" || name == "img"; }
fn cue(source: const u8[:], at: i64) -> bool {
    if at == 0 { return true; }
    var i = at; while i > 0 && space(source[i - 1]) { i--; }
    if i == 0 { return true; }
    let c = source[i - 1];
    if c == '(' || c == '{' || c == '=' || c == ':' || c == ',' || c == ';' || c == '>' || c == '/' { return true; }
    var end = i; while i > 0 && alpha(source[i - 1]) { i--; }
    return end - i == 6 && source[i..end] == "return";
}
fn has_name(ctx: const Context&, name: const u8[:]) -> bool {
    var at: i64 = 0;
    while at < ctx.used.len {
        var end = at; while end < ctx.used.len && ctx.used[end] != 0 { end++; }
        if end > at && ctx.used[at..end] == name { return true; }
        if end >= ctx.used.len { break; } at = end + 1;
    }
    return false;
}
fn add_used(ctx: Context&, source: const u8[:], start: i64, end: i64) {
    if end <= start || end - start >= 128 || has_name(ctx, source[start..end]) { return; }
    if ctx.used.len + (end - start) + 1 > 8192 { return; }
    ctx.used.append(source[start..end]); ctx.used.push(0);
}
fn skip_string(source: const u8[:], at: i64, quote: u8) -> i64 {
    var i = at + 1;
    while i < source.len { if source[i] == '\\' { i += 2; } else if source[i] == quote { return i + 1; } else { i++; } }
    return source.len;
}
fn skip_expression(source: const u8[:], at: i64) -> i64 {
    var i = at; var depth: i64 = 1;
    while i < source.len && depth > 0 {
        if source[i] == '"' || source[i] == '\'' { i = skip_string(source, i, source[i]); continue; }
        if i + 1 < source.len && source[i] == '/' && source[i + 1] == '/' { i += 2; while i < source.len && source[i] != '\n' { i++; } continue; }
        if i + 1 < source.len && source[i] == '/' && source[i + 1] == '*' { let end = completion_projection::block_comment_end(source, i); if end < 0 { return source.len; } i = end; continue; }
        if source[i] == '{' { depth++; } else if source[i] == '}' { depth--; }
        i++;
    }
    return i;
}
fn set_prefix(ctx: Context&, source: const u8[:], start: i64, end: i64) {
    ctx.prefix.clear(); ctx.replace_start = start; ctx.replace_end = end;
    if end > start && end - start < 128 { ctx.prefix.append(source[start..end]); }
}
fn collect_attributes(ctx: Context&, source: const u8[:], start: i64, cursor: i64) {
    var i = start;
    while i < cursor {
        while i < cursor && space(source[i]) { i++; }
        if i >= cursor { break; }
        let name_start = i; while i < cursor && name_char(source[i]) { i++; }
        let name_end = i; while i < cursor && space(source[i]) { i++; }
        if name_end == name_start { i++; continue; }
        if i >= cursor { break; }
        if source[i] == '=' {
            i++; while i < cursor && space(source[i]) { i++; }
            if i >= cursor { break; }
            if source[i] == '"' || source[i] == '\'' {
                let end = skip_string(source, i, source[i]);
                if end > cursor || (end == cursor && source[cursor - 1] != source[i]) { break; }
                i = end; add_used(ctx, source, name_start, name_end);
            } else if source[i] == '{' {
                let end = skip_expression(source, i + 1);
                if end > cursor { break; }
                i = end; add_used(ctx, source, name_start, name_end);
            } else {
                while i < cursor && !space(source[i]) { i++; }
                if i <= cursor { add_used(ctx, source, name_start, name_end); }
            }
        } else { add_used(ctx, source, name_start, name_end); }
    }
}

fn inspect(source: const u8[:], cursor: i64) -> Context {
    var ctx = Context {};
    let limit = if cursor < 0 { 0 } else if cursor > source.len { source.len } else { cursor };
    var stack: Open[64] = [Open {}; 64]; var top: i64 = 0; var i: i64 = 0; var suppress_close = false; var in_expression = false;
    var line_comment = false; var block_comment: i64 = 0; var quote: u8 = 0;
    while i < limit {
        if line_comment { if source[i] == '\n' { line_comment = false; } i++; continue; }
        if block_comment > 0 { if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment++; i += 2; } else if i + 1 < limit && source[i] == '*' && source[i + 1] == '/' { block_comment--; i += 2; } else { i++; } continue; }
        if quote != 0 { i = skip_string(source, i, quote); quote = 0; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '/' { line_comment = true; i += 2; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment = 1; i += 2; continue; }
        if source[i] == '"' || source[i] == '\'' { quote = source[i]; i = skip_string(source, i, quote); quote = 0; continue; }
        if source[i] == '<' && i + 1 < limit && source[i + 1] == '!' { i += 1; continue; }
        if source[i] == '{' && top > 0 { let expression_end = skip_expression(source, i + 1); if cursor > i && cursor <= expression_end { in_expression = true; i = limit; continue; } i = expression_end; continue; }
        if source[i] == '<' && (i + 1 >= limit || source[i + 1] == '/' || source[i + 1] == '>' || alpha(source[i + 1])) {
            if i + 1 < limit && source[i + 1] == '/' {
                let start = i; var p = i + 2; while p < limit && space(source[p]) { p++; }; let ns = p; while p < limit && name_char(source[p]) { p++; }
                if p < limit && source[p] == '>' && top > 0 && stack[top - 1].name == source[ns..p] { top--; }
                if cursor >= start && cursor <= p { ctx.mode = CLOSE_TAG; ctx.tag_start = start; set_prefix(ctx, source, ns, p); }
                i = p; continue;
            }
            if !cue(source, i) && top == 0 { i++; continue; }
            let start = i; var p = i + 1; var frag = false;
            if p < limit && source[p] == '>' { frag = true; p++; }
            let ns = p; if !frag { while p < limit && name_char(source[p]) { p++; } }
            if !frag && p == ns {
                if cursor == i + 1 { ctx.mode = OPEN_TAG; ctx.tag_start = i; set_prefix(ctx, source, i + 1, i + 1); }
                i++; continue;
            }
            let tag_end = p; if tag_end - ns >= 128 { return Context {}; } var self_close = false; var finished = frag; var unterminated = false;
            while p < limit && !frag {
                if source[p] == '"' || source[p] == '\'' {
                    let end = skip_string(source, p, source[p]);
                    if end > limit || (end == limit && source[limit - 1] != source[p]) { p = limit; unterminated = true; break; }
                    p = end; continue;
                }
                if source[p] == '{' { let expression_end = skip_expression(source, p + 1); if cursor > p && cursor <= expression_end { in_expression = true; } p = expression_end; continue; }
                if source[p] == '/' && p + 1 < limit && source[p + 1] == '>' { self_close = true; finished = true; p += 2; break; }
                if source[p] == '>' { finished = true; p++; break; }
                p++;
            }
            if cursor >= start && cursor <= p && !unterminated {
                ctx.tag_start = start; ctx.fragment = frag;
                if cursor <= tag_end && !(frag && cursor == p) { ctx.mode = OPEN_TAG; set_prefix(ctx, source, ns, if cursor < tag_end { cursor } else { tag_end }); }
                else if (!finished || cursor < p) && !(cursor > 0 && source[cursor - 1] == '>') { ctx.mode = ATTRIBUTE; ctx.tag.clear(); if !frag { ctx.tag.append(source[ns..tag_end]); } collect_attributes(ctx, source, tag_end, cursor); var ps = cursor; while ps > tag_end && name_char(source[ps - 1]) { ps--; } set_prefix(ctx, source, ps, cursor); }
                else { ctx.mode = FINISHED_OPEN; suppress_close = self_close || void_tag(source[ns..tag_end]); }
            }
            if finished && !self_close && !void_tag(source[ns..tag_end]) { if top >= 64 { return Context {}; } stack[top] = Open { name: [], start: start, fragment: frag, void: false }; stack[top].name.append(source[ns..tag_end]); top++; }
            i = if p > i { p } else { i + 1 }; continue;
        }
        i++;
    }
    if block_comment > 0 || line_comment { return Context {}; }
    if top > 0 && !suppress_close { ctx.top.append(stack[top - 1].name); ctx.fragment = stack[top - 1].fragment; }
    ctx.plain_text = top > 0 && !in_expression;
    return ctx;
}
fn record_field_context(source: const u8[:], cursor: i64) -> Context {
    var ctx = Context {};
    let limit = if cursor < 0 { 0 } else if cursor > source.len { source.len } else { cursor };
    if limit < source.len && source[limit] == ':' { return ctx; }
    var quote: u8 = 0; var line_comment = false; var block_comment: i64 = 0; var braces: i64[256] = [0; 256]; var brace_parens: i64[256] = [0; 256]; var brace_brackets: i64[256] = [0; 256]; var brace_count: i64 = 0; var paren_depth: i64 = 0; var bracket_depth: i64 = 0; var i: i64 = 0;
    while i < limit {
        if line_comment { if source[i] == '\n' { line_comment = false; } i++; continue; }
        if block_comment > 0 { if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment++; i += 2; } else if i + 1 < limit && source[i] == '*' && source[i + 1] == '/' { block_comment--; i += 2; } else { i++; } continue; }
        if quote != 0 { if source[i] == '\\' { i += 2; continue; } if source[i] == quote { quote = 0; } i++; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '/' { line_comment = true; i += 2; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment = 1; i += 2; continue; }
        if source[i] == '"' || source[i] == '\'' { quote = source[i]; i++; continue; }
        if source[i] == '(' { paren_depth++; }
        else if source[i] == ')' { if paren_depth > 0 { paren_depth--; } }
        else if source[i] == '[' { bracket_depth++; }
        else if source[i] == ']' { if bracket_depth > 0 { bracket_depth--; } }
        else if source[i] == '{' { if brace_count >= 256 { return ctx; } braces[brace_count] = i; brace_parens[brace_count] = paren_depth; brace_brackets[brace_count] = bracket_depth; brace_count++; }
        else if source[i] == '}' && brace_count > 0 { brace_count--; }
        i++;
    }
    if line_comment || block_comment > 0 || quote != 0 || brace_count == 0 { return ctx; }
    let brace_index = brace_count - 1; let brace = braces[brace_index];
    if paren_depth != brace_parens[brace_index] || bracket_depth != brace_brackets[brace_index] { return ctx; }
    var field_start = limit; while field_start > 0 && member_name_char(source[field_start - 1]) { field_start--; }
    var before_field = field_start;
    loop {
        while before_field > brace + 1 && space(source[before_field - 1]) { before_field--; }
        if before_field >= 2 && source[before_field - 2..before_field] == "*/" {
            var comment_start = before_field - 2; while comment_start > brace && source[comment_start - 1..comment_start + 1] != "/*" { comment_start--; }
            if comment_start <= brace { return ctx; }
            before_field = comment_start - 1; continue;
        }
        break;
    }
    if before_field <= brace || (source[before_field - 1] != '{' && source[before_field - 1] != ',') { return ctx; }
    var record_end = brace; while record_end > 0 && space(source[record_end - 1]) { record_end--; }
    var member_end = record_end; while member_end > 0 && member_name_char(source[member_end - 1]) { member_end--; }
    if member_end == record_end { return ctx; }
    if member_end >= 2 && source[member_end - 1] == ':' && source[member_end - 2] == ':' {
        let alias_end = member_end - 2; var alias_start = alias_end;
        while alias_start > 0 && member_name_char(source[alias_start - 1]) { alias_start--; }
        if alias_start == alias_end || alias_end - alias_start > 128 || record_end - member_end > 128 { return ctx; }
        if limit - field_start > 128 { return ctx; }
        ctx.mode = IMPORTED_RECORD_FIELD; ctx.tag.append(source[alias_start..alias_end]); ctx.record.append(source[member_end..record_end]);
        set_prefix(ctx, source, field_start, limit); return ctx;
    }
    var record_start = record_end; while record_start > 0 && member_name_char(source[record_start - 1]) { record_start--; }
    if record_start == record_end || record_end - record_start > 128 || limit - field_start > 128 { return ctx; }
    var keyword_end = record_start; while keyword_end > 0 && space(source[keyword_end - 1]) { keyword_end--; }
    var keyword_start = keyword_end; while keyword_start > 0 && member_name_char(source[keyword_start - 1]) { keyword_start--; }
    if keyword_end - keyword_start == 6 && source[keyword_start..keyword_end] == "struct" { return ctx; }
    ctx.mode = LOCAL_RECORD_FIELD; ctx.record.append(source[record_start..record_end]);
    set_prefix(ctx, source, field_start, limit); return ctx;
}
// Recognize only conservative record-constructor field shapes. The compiler/
// LSP layer resolves local names and aliases against parsed metadata; this
// scanner never invents module names or treats arbitrary dotted text as a
// record reference.
fn imported_member(source: const u8[:], cursor: i64) -> Context {
    var ctx = Context {};
    let limit = if cursor < 0 { 0 } else if cursor > source.len { source.len } else { cursor };
    let field_ctx = record_field_context(source, limit); if field_ctx.mode == IMPORTED_RECORD_FIELD || field_ctx.mode == LOCAL_RECORD_FIELD { return field_ctx; }
    var line_comment = false; var block_comment: i64 = 0; var quote: u8 = 0; var i: i64 = 0;
    while i < limit {
        if line_comment { if source[i] == '\n' { line_comment = false; } i++; continue; }
        if block_comment > 0 { if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment++; i += 2; } else if i + 1 < limit && source[i] == '*' && source[i + 1] == '/' { block_comment--; i += 2; } else { i++; } continue; }
        if quote != 0 { if source[i] == '\\' { i += 2; continue; } if source[i] == quote { quote = 0; } i++; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '/' { line_comment = true; i += 2; continue; }
        if i + 1 < limit && source[i] == '/' && source[i + 1] == '*' { block_comment = 1; i += 2; continue; }
        if source[i] == '"' || source[i] == '\'' { quote = source[i]; i++; continue; }
        i++;
    }
    if line_comment || block_comment > 0 || quote != 0 { return ctx; }
    if inspect(source, limit).plain_text { return ctx; }
    var member_start = limit; while member_start > 0 && member_name_char(source[member_start - 1]) { member_start--; }
    if member_start > 0 && source[member_start - 1] == '.' {
        let enum_end = member_start - 1; var enum_start = enum_end;
        while enum_start > 0 && member_name_char(source[enum_start - 1]) { enum_start--; }
        if enum_start < enum_end && enum_start >= 2 && source[enum_start - 1] == ':' && source[enum_start - 2] == ':' {
            let alias_end = enum_start - 2; var alias_start = alias_end;
            while alias_start > 0 && member_name_char(source[alias_start - 1]) { alias_start--; }
            if alias_start < alias_end {
                ctx.mode = ENUM_MEMBER; ctx.tag.append(source[alias_start..alias_end]); ctx.record.append(source[enum_start..enum_end]);
                set_prefix(ctx, source, member_start, limit); return ctx;
            }
        } else if enum_start < enum_end && alpha(source[enum_start]) &&
            (enum_start == 0 || (!member_name_char(source[enum_start - 1]) && source[enum_start - 1] != '.' && source[enum_start - 1] != ':')) {
            ctx.mode = ENUM_MEMBER; ctx.record.append(source[enum_start..enum_end]);
            set_prefix(ctx, source, member_start, limit); return ctx;
        }
    }
    if member_start < 2 || source[member_start - 1] != ':' || source[member_start - 2] != ':' { return ctx; }
    var alias_end = member_start - 2; var alias_start = alias_end;
    while alias_start > 0 && member_name_char(source[alias_start - 1]) { alias_start--; }
    if alias_end <= alias_start || !alpha(source[alias_start]) || (alias_start > 0 && source[alias_start - 1] == '.') { return ctx; }
    ctx.mode = IMPORTED_MEMBER; ctx.tag.append(source[alias_start..alias_end]);
    set_prefix(ctx, source, member_start, limit); return ctx;
}
fn has_attribute(ctx: const Context&, name: const u8[:]) -> bool { return has_name(ctx, name); }
fn closing_text(ctx: const Context&, source: const u8[:], cursor: i64, out: u8[>..]&) -> bool {
    if ctx.mode != FINISHED_OPEN || cursor < 0 || cursor > source.len { return false; }
    if !ctx.fragment && (ctx.top.len == 0 || void_tag(ctx.top)) { return false; }
    var desired: u8[>..] = [];
    if ctx.fragment { desired.append("</>"); } else { desired.append("</"); desired.append(ctx.top); desired.push('>'); }
    var at = cursor; while at < source.len && space(source[at]) { at++; }
    if starts_with(source[at..], desired) { return false; }
    out.append(desired); return true;
}
