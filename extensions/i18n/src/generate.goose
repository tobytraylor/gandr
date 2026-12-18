// Catalog-to-Goose compiler. No translation parser is linked into generated apps.
import std;
import os;
import json;

struct Text { start: i64 = 0, len: i64 = 0 }
struct Input { name: Text = Text {}, kind: i32 = 0 }
struct Message {
    name:         Text    = Text {}, inputs: Input[4] = [Input {}; 4], count: i64 = 0,
    translations: Text[8] = [Text {}; 8],
}
struct Choice { key: Text = Text {}, start: i64 = 0, end: i64 = 0, exact: i64 = 0, has_exact: bool = false }
var arena:    u8[>..]      = [];
var locales:  Text[>..]    = [];
var variants: Text[>..]    = [];
var messages: Message[>..] = [];
var base = Text {};

fn store(bytes: const u8[:]) -> Text {
    let value = Text { start: arena.len, len: bytes.len }; arena.append(bytes); return value;
}
fn view(value: Text) -> const u8[:] { return arena[value.start..value.start + value.len]; }
fn fail(path: const u8[:], message: const u8[:]) {
    write_stderr(str(path, ": ", message, "\n")); exit(2);
}
fn object(node: json::Node?, path: const u8[:]) {
    if !node { fail(path, "expected an object"); }
    match node.val { Obj => {}, _ => { fail(path, "expected an object"); } }
    var item = node.first;
    while item {
        var other = item.next;
        while other { if item.key == other.key { fail(path, str("duplicate key: ", item.key)); } other .= other.next; }
        item .= item.next;
    }
}
fn identifier(value: const u8[:], path: const u8[:]) {
    if value.len == 0 || value.len > 64 { fail(path, "expected an identifier of 1–64 bytes"); }
    for c, i in value {
        if !((c >= 'a' && c <= 'z') || (i > 0 && c >= '0' && c <= '9') || c == '_') {
            fail(path, str("use lowercase identifiers with underscores: ", value));
        }
    }
    let reserved = "|fn|let|var|const|struct|enum|namespace|import|extern|export|return|if|else|for|while|match|true|false|break|continue|base_locale|";
    if find(reserved, str("|", value, "|")) >= 0 { fail(path, str("reserved identifier: ", value)); }
}
fn locale_variant(value: const u8[:], path: const u8[:]) -> Text {
    if value.len == 0 || value.len > 32 { fail(path, "locale code must contain 1–32 bytes"); }
    var out: u8[>..] = [];
    for c in value {
        if c == '-' { out.push('_'); }
        else if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') { out.push(c); }
        else if c >= 'A' && c <= 'Z' { out.push(c + 32); }
        else { fail(path, "unsupported locale identifier"); }
    }
    identifier(out, path); return store(out);
}
fn parse_config(root: json::Node?, path: const u8[:]) {
    object(root, path); assert(root);
    var field = root.first;
    while field {
        if field.key != "baseLocale" && field.key != "locales" && field.key != "messages" { fail(path, str("unknown configuration field: ", field.key)); }
        field .= field.next;
    }
    let base_name, base_ok = json::as_string(json::member(root, "baseLocale"));
    if !base_ok { fail(path, "baseLocale must be a string"); } base = store(base_name);
    let configured = json::member(root, "locales");
    if !configured { fail(path, "locales must be a nonempty array"); }
    match configured.val { Arr => {}, _ => { fail(path, "locales must be an array"); } }
    var locale = configured.first; var found_base = false;
    while locale {
        let code, ok = json::as_string(locale);
        if !ok || locales.len >= 8 { fail(path, "configure at most eight string locale codes"); }
        let variant = locale_variant(code, path);
        for prior in variants { if view(prior) == view(variant) { fail(path, "locale identifiers collide"); } }
        locales.push(store(code)); variants.push(variant); found_base = found_base || code == base_name;
        locale .= locale.next;
    }
    if locales.len == 0 || !found_base { fail(path, "baseLocale must appear in nonempty locales"); }
    let declarations = json::member(root, "messages"); object(declarations, path); assert(declarations);
    var message = declarations.first;
    while message {
        if messages.len >= 128 { fail(path, "starter supports at most 128 messages"); }
        identifier(message.key, path); object(message, path);
        var record = Message { name: store(message.key) }; var input = message.first;
        while input {
            if record.count >= 4 { fail(path, "starter supports at most four inputs per message"); }
            identifier(input.key, path); let type_name, ok = json::as_string(input);
            if !ok || (type_name != "string" && type_name != "i64" && type_name != "bool") { fail(path, "input type must be string, i64 or bool"); }
            record.inputs[record.count] = Input { name: store(input.key), kind: if type_name == "string" { 1 } else if type_name == "i64" { 2 } else { 3 } };
            record.count++; input .= input.next;
        }
        messages.push(record); message .= message.next;
    }
    if messages.len == 0 { fail(path, "declare at least one message"); }
}
fn load_catalog(path: const u8[:], locale: i64) {
    var bytes: u8[>..]         = []; if !read_file(path, bytes) { fail(path, "cannot read catalog"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(bytes, nodes, decoded); if error.len > 0 { fail(path, error); } object(root, path); assert(root);
    var seen: bool[128] = [false; 128]; var item = root.first;
    while item {
        var index: i64 = -1;
        for message, i in messages { if view(message.name) == item.key { index = i; } }
        if index < 0 { fail(path, str("unknown message: ", item.key)); }
        let text, ok = json::as_string(item);
        if !ok || text.len > 4096 { fail(path, str("message must be a string of at most 4096 bytes: ", item.key)); }
        messages[index].translations[locale] = store(text); seen[index] = true; item .= item.next;
    }
    for message, i in messages { if !seen[i] { fail(path, str("missing translation: ", view(message.name))); } }
}
fn emit_literal(out: u8[>..]&, bytes: const u8[:]) {
    if bytes.len == 0 { return; }
    out.append("            out.append("); json::format_string(out, bytes); out.append(");\n");
}
fn ws(c: u8) -> bool { return c == ' ' || c == '\t' || c == '\n' || c == '\r'; }
fn trim_start(text: const u8[:], at: i64, end: i64) -> i64 { var p = at; while p < end && ws(text[p]) { p++; } return p; }
fn trim_end(text: const u8[:], at: i64, end: i64) -> i64 { var p = end; while p > at && ws(text[p - 1]) { p--; } return p; }
fn input_index(message: const Message&, name: const u8[:]) -> i64 {
    for i in message.count { if view(message.inputs[i].name) == name { return i; } }
    return -1;
}
fn integer(text: const u8[:]) -> i64, bool {
    if text.len == 0 || (text.len > 1 && text[0] == '0') || (text.len > 2 && text[0] == '-' && text[1] == '0') { return 0, false; }
    var at: i64 = if text[0] == '-' { 1 } else { 0 }; if at == text.len { return 0, false; }
    for c in text[at..] { if c < '0' || c > '9' { return 0, false; } }
    let value, ok = parse_int(text); if !ok { return 0, false; }
    return value, true;
}
fn language(name: const u8[:], code: const u8[:]) -> bool {
    if name == code { return true; }
    return name.len > code.len && name[..code.len] == code && name[code.len] == '_';
}
fn matching_brace(text: const u8[:], open: i64, end: i64, context: const u8[:]) -> i64 {
    var depth: i64 = 1; var p = open + 1;
    while p < end { if text[p] == '{' { depth++; } else if text[p] == '}' { depth--; if depth == 0 { return p; } } p++; }
    fail(context, "unclosed placeholder or ICU argument"); return -1;
}
fn emit_body(out: u8[>..]&, text: const u8[:], start: i64, end: i64, message: const Message&, context: const u8[:], used: bool[4]&, plural_index: i64) {
    var at = start; var literal = start;
    while at < end {
        if text[at] == '}' { fail(context, "unmatched closing brace"); }
        if text[at] != '{' { if plural_index >= 0 && text[at] == '#' { emit_literal(out, text[literal..at]); format(out, "            format(out, arg_", view(message.inputs[plural_index].name), ");\n"); at++; literal = at; } else { at++; } continue; }
        emit_literal(out, text[literal..at]); var close = at + 1; while close < end && text[close] != '}' { close++; }
        if close >= end { fail(context, "nested ICU choices are not supported in this bounded subset"); }
        let name = text[at + 1..close]; let index = input_index(message, name); if index < 0 { fail(context, str("unknown placeholder: {", name, "}")); }
        used[index] = true; format(out, "            format(out, arg_", view(message.inputs[index].name), ");\n"); at = close + 1; literal = at;
    }
    emit_literal(out, text[literal..end]);
}
fn parse_choices(text: const u8[:], start: i64, end: i64, choices: Choice[8]&, count: i64&, context: const u8[:]) {
    var p = start;
    while true {
        p = trim_start(text, p, end); if p >= end { break; }
        if count >= 8 { fail(context, "at most eight ICU choices are supported"); }
        let key_start = p; while p < end && !ws(text[p]) && text[p] != '{' { p++; }
        let key_end = p; p = trim_start(text, p, end);
        if key_end == key_start || p >= end || text[p] != '{' { fail(context, "expected ICU choice key followed by a braced message"); }
        let close = matching_brace(text, p, end, context);
        let key = text[key_start..key_end]; var exact: i64 = 0; var has_exact = false;
        if key.len > 1 && key[0] == '=' {
            let number = key[1..]; let value, ok = integer(number); if !ok { fail(context, "exact plural keys must be = followed by a canonical integer"); } exact = value; has_exact = true;
        }
        for prior in count { if view(choices[prior].key) == key { fail(context, "duplicate ICU choice"); } }
        choices[count] = Choice { key: store(key), start: p + 1, end: close, exact: exact, has_exact: has_exact }; count++; p = close + 1;
    }
}
fn emit_choice(out: u8[>..]&, text: const u8[:], kind: const u8[:], name: const u8[:], start: i64, end: i64, message: const Message&, context: const u8[:], used: bool[4]&, locale: i64) {
    var choices: Choice[8] = [Choice {}; 8]; var count: i64 = 0; parse_choices(text, start, end, choices, count, context);
    var other:   i64       = -1; let index = input_index(message, name);
    if index < 0 { fail(context, str("unknown ICU argument: ", name)); }
    used[index] = true;
    if kind == "select" && message.inputs[index].kind != 1 { fail(context, "select arguments must be declared as string"); }
    if kind == "plural" && message.inputs[index].kind != 2 { fail(context, "plural arguments must be declared as i64"); }
    if kind == "plural" { let locale_name = view(variants[locale]); if !language(locale_name, "en") && !language(locale_name, "es") { fail(context, "integer plural rules are currently supported only for en and es locales"); } }
    for i in count { if view(choices[i].key) == "other" { other = i; } }
    if other < 0 { fail(context, str(kind, " requires an other choice")); }
    if other != count - 1 { fail(context, str(kind, " requires other to be the final choice")); }
    var emitted: bool = false;
    for pass in 2 {
        for i in count {
            let choice = choices[i]; if i == other { continue; }
            let exact_pass = pass == 0; if choice.has_exact != exact_pass { continue; }
            if kind == "plural" && !choice.has_exact && view(choice.key) != "one" && view(choice.key) != "many" { fail(context, "en/es integer plurals support only =integer, one, many and other"); }
            if kind == "plural" && view(choice.key) == "many" && language(view(variants[locale]), "en") { fail(context, "English integer plurals do not support many"); }
            if kind == "plural" && view(choice.key) == "many" && language(view(variants[locale]), "en") { continue; }
            if emitted { out.append(" else "); } emitted = true;
            out.append("if ");
            if kind == "select" { format(out, "arg_", name, " == "); json::format_string(out, view(choice.key)); }
            else if choice.has_exact { format(out, "arg_", name, " == ", choice.exact); }
            else if view(choice.key) == "many" { format(out, "arg_", name, " % 1000000 == 0 && arg_", name, " != 0"); }
            else { format(out, "(arg_", name, " == 1 || arg_", name, " == -1)"); }
            out.append(" {\n"); emit_body(out, text, choice.start, choice.end, message, context, used, if kind == "plural" { index } else { -1 }); out.append("        }");
        }
    }
    if other >= 0 { if emitted { out.append(" else"); } out.append(" {\n"); let choice = choices[other]; emit_body(out, text, choice.start, choice.end, message, context, used, if kind == "plural" { index } else { -1 }); out.append("        }"); }
    out.append("\n");
}
fn emit_range(out: u8[>..]&, text: const u8[:], start: i64, end: i64, message: const Message&, context: const u8[:], used: bool[4]&, plural_index: i64, locale: i64) {
    var at = start; var literal = start;
    while at < end {
        if text[at] == '}' { fail(context, "unmatched closing brace"); }
        if text[at] != '{' {
            if plural_index >= 0 && text[at] == '#' { emit_literal(out, text[literal..at]); format(out, "            format(out, arg_", view(message.inputs[plural_index].name), ");\n"); at++; literal = at; } else { at++; }
            continue;
        }
        emit_literal(out, text[literal..at]); let close = matching_brace(text, at, end, context); let inner = text[at + 1..close];
        var comma: i64 = -1; for c, i in inner { if c == ',' { comma = i; break; } }
        if comma < 0 {
            let name = inner; let index = input_index(message, name); if index < 0 { fail(context, str("unknown placeholder: {", name, "}")); }
            used[index] = true; format(out, "            format(out, arg_", view(message.inputs[index].name), ");\n");
        } else {
            let name_end = trim_end(inner, 0, comma); let name = inner[..name_end]; let second0 = trim_start(inner, comma + 1, inner.len); var comma2: i64 = -1; for c, i in inner[second0..] { if c == ',' { comma2 = second0 + i; break; } }
            if comma2 < 0 { fail(context, "ICU argument requires type and choices"); }
            let kind_end = trim_end(inner, second0, comma2); let kind = inner[second0..kind_end];
            if kind != "select" && kind != "plural" { fail(context, "supported ICU types are select and plural"); }
            emit_choice(out, inner, kind, name, comma2 + 1, inner.len, message, context, used, locale);
        }
        at = close + 1; literal = at;
    }
    emit_literal(out, text[literal..end]);
}
fn emit_template(out: u8[>..]&, message: const Message&, locale: i64) {
    let text = view(message.translations[locale]); let context = str(view(locales[locale]), ":", view(message.name));
    var used: bool[4] = [false; 4]; emit_range(out, text, 0, text.len, message, context, used, -1, locale);
    for i in message.count { if !used[i] { fail(context, str("translation omits declared input: ", view(message.inputs[i].name))); } }
}
fn emit(out: u8[>..]&) {
    out.append("// Generated from catalogs. Edit the catalogs, not this file.\nnamespace messages;\nimport std;\n\nenum Locale { ");
    for variant, i in variants { if i > 0 { out.append(", "); } out.append(view(variant)); } out.append(" }\n");
    for locale, i in locales { if view(locale) == view(base) { format(out, "fn base_locale() -> Locale { return Locale.", view(variants[i]), "; }\n"); } }
    for message in messages {
        format(out, "\nfn ", view(message.name), "(locale: Locale");
        for i in message.count {
            let input = message.inputs[i]; format(out, ", arg_", view(input.name), ": ", if input.kind == 1 { "const u8[:]" } else if input.kind == 2 { "i64" } else { "bool" });
        }
        out.append(") -> u8[>..] {\n    var out: u8[>..] = [];\n    match locale {\n");
        for variant, i in variants { format(out, "        ", view(variant), " => {\n"); emit_template(out, message, i); out.append("        },\n"); }
        out.append("    }\n    return out;\n}\n");
    }
}
fn main() {
    let argv = args(); if argv.len != 3 { fail("i18n-generate", "usage: i18n-generate CATALOG_CONFIG OUTPUT.goose"); }
    var bytes: u8[>..]         = []; if !read_file(argv[1], bytes) { fail(argv[1], "cannot read configuration"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = [];
    let root, error = json::parse(bytes, nodes, decoded); if error.len > 0 { fail(argv[1], error); }
    parse_config(root, argv[1]);
    var slash: i64 = -1; for c, i in argv[1] { if c == '/' { slash = i; } }
    let directory = if slash >= 0 { argv[1][..slash + 1] } else { "" };
    for locale, i in locales { load_catalog(str(directory, "messages/", view(locale), ".json"), i); }
    var out: u8[>..] = []; emit(out);
    if !write_file_atomic(argv[2], out) { fail(argv[2], "cannot write generated module"); }
    print("Generated ", messages.len, " typed messages for ", locales.len, " locales");
}
