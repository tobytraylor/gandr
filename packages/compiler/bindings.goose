import text from "../runtime/tasks/third_party/goose_text";
// Standard-definition browser binding generator. All parsing/lowering is Goose.
import std;
import os;
import json;
import common;
import sha256;
namespace g = gs;
struct File { name: g::Text, text: g::Text }
struct Token { text: g::Text, file: i64, pos: i64 }
struct Interface { name: g::Text, base: g::Text = g::Text {}, callback: bool = false, mixin: bool = false }
struct Member { owner: g::Text, first: i64, end: i64 }
struct Include { owner: g::Text, mixin: g::Text }
struct Type { kind: i32 = 0, name: g::Text = g::Text {}, nullable: bool = false, inner: g::Text = g::Text {} }
struct Arg { typ: Type, optional: bool = false }
struct Binding { owner: g::Text, member: g::Text, name: g::Text, kind: g::Text, result: Type, first: i64 = 0, count: i64 = 0, root: g::Text = g::Text {}, cleanup: g::Text = g::Text {} }
var files:         File[>..]      = []; var tokens: Token[>..] = [];
var interfaces:    Interface[>..] = []; var members: Member[>..] = []; var includes: Include[>..] = [];
var callback_args: Type[>..]      = [];
var emitted_names: g::Text[>..]   = [];
var arguments:     Arg[>..]       = []; var bindings: Binding[>..] = []; var used: g::Text[>..] = []; var callbacks: g::Text[>..] = []; var promises: g::Text[>..] = [];
const UNIT: i32 = 0; const BOOL: i32 = 1; const INT: i32 = 2; const FLOAT: i32 = 3; const TEXT: i32 = 4; const OBJECT: i32 = 5; const CALLBACK: i32 = 6; const PROMISE: i32 = 7;
fn fail(message: const u8[:], at: i64 = -1) {
    var out: u8[>..] = [];
    if at >= 0 && at < tokens.len {
        let t = tokens[at]; let f = files[t.file]; var line: i64 = 1; var column: i64 = 1;
        for c in g::view(f.text)[..t.pos] { if c == '\n' { line++; column = 1; } else { column++; } }
        format(out, g::view(f.name), ":", line, ":", column, ": ");
    } else { out.append("gbind: "); }
    format(out, message, "\n"); write_stderr(out); exit(1);
}
fn word(i: i64, s: const u8[:]) -> bool { i >= 0 && i < tokens.len && g::eq(tokens[i].text, s) }
fn ident(t: g::Text) -> bool { if t.len == 0 { return false; } for keyword in ["fn", "self", "let", "var", "struct", "enum", "namespace", "import", "return", "if", "else", "while", "for", "match", "guard", "from", "as", "const", "true", "false", "null", "break", "continue", "loop", "recursive", "root", "export", "in"] { if g::eq(t, keyword) { return false; } } for c, i in g::view(t) { if !g::name_char(c) || (i == 0 && !g::name_start(c)) { return false; } } return true; }
fn string(n: json::Node?, key: const u8[:]) -> g::Text { let value, ok = json::as_string(json::member(n, key)); if !ok { fail("selection requires a string field"); } return g::store(value); }
fn add_unique(list: g::Text[>..]&, name: g::Text) { for old in list { if g::same(old, name) { return; } } list.push(name); }
fn reserve(name: g::Text) { for old in emitted_names { if g::same(old, name) { fail("selected name collides with a generated type/helper"); } } emitted_names.push(name); }
fn keys(n: json::Node?, allowed: const u8[:]) {
    guard n else { fail("expected selection object"); return; }
    match n.val { Obj => {}, _ => { fail("expected selection object"); return; } }
    var c = n.first; while c {
        let needle = str("|", c.key, "|"); var known = false;
        for i in allowed.len { if i + needle.len <= allowed.len && allowed[i..i + needle.len] == needle { known = true; break; } }
        if !known { fail("unknown selection field"); } c .= c.next;
    }
}
fn array(n: json::Node?) { guard n else { fail("expected selection array"); return; } match n.val { Arr => {}, _ => { fail("expected selection array"); } } }
fn interface_index(name: g::Text) -> i64 { for item, i in interfaces { if g::same(item.name, name) { return i; } } return -1; }
fn lex(file: i64) {
    let source = g::view(files[file].text); var i: i64 = 0;
    while i < source.len {
        if g::is_space(source[i]) { i++; continue; }
        if i + 1 < source.len && source[i] == '/' && source[i + 1] == '/' { while i < source.len && source[i] != '\n' { i++; } continue; }
        if i + 1 < source.len && source[i] == '/' && source[i + 1] == '*' {
            i += 2; while i + 1 < source.len && !(source[i] == '*' && source[i + 1] == '/') { i++; }
            if i + 1 >= source.len { fail("unterminated IDL comment"); } i += 2; continue;
        }
        let start = i; let c = source[i]; i++;
        if g::name_start(c) || (c >= '0' && c <= '9') { while i < source.len && g::name_char(source[i]) { i++; } }
        else if c == '"' || c == 39 {
            while i < source.len && source[i] != c { if source[i] == '\\' { i++; } i++; }
            if i >= source.len { fail("unterminated IDL string"); } i++;
        }
        tokens.push(Token { text: g::store(source[start..i]), file: file, pos: start });
    }
}
fn balanced(i: i64, open: const u8[:], close: const u8[:]) -> i64 {
    if !word(i, open) { fail("expected opening delimiter", i); } var depth: i64 = 1; var p = i + 1;
    while p < tokens.len { if word(p, open) { depth++; } if word(p, close) { depth--; if depth == 0 { return p + 1; } } p++; } fail("unterminated IDL delimiter", i); return p;
}
fn attributes(i: i64) -> i64 { var p = i; while word(p, "[") { p = balanced(p, "[", "]"); } return p; }
fn parse(first: i64, end: i64) {
    var i = first;
    while i < end {
        i = attributes(i); let start = i; var callback = false;
        if word(i, "partial") { i++; }
        if word(i, "callback") && word(i + 1, "interface") { callback = true; i++; }
        if word(i, "interface") {
            i++; var mixin = false; if word(i, "mixin") { mixin = true; i++; }
            let name = tokens[i].text; i++; if !ident(name) { fail("invalid interface name", i - 1); }
            var base = g::Text {}; if word(i, ":") { base = tokens[i + 1].text; i += 2; }
            if !word(i, "{") { fail("expected interface body", i); }
            let finish = balanced(i, "{", "}");
            let old = interface_index(name);
            if old < 0 { interfaces.push(Interface { name: name, base: base, callback: callback, mixin: mixin }); }
            else if base.len > 0 { interfaces[old].base = base; }
            i++; var begin = i;
            while i < finish - 1 {
                if word(i, "[") { i = balanced(i, "[", "]"); continue; }
                if word(i, "(") { i = balanced(i, "(", ")"); continue; }
                if word(i, "{") { i = balanced(i, "{", "}"); continue; }
                if word(i, ";") { members.push(Member { owner: name, first: begin, end: i }); begin = i + 1; } i++;
            }
            if begin != finish - 1 { fail("expected member semicolon", begin); }
            i = finish; if !word(i, ";") { fail("expected interface semicolon", i); } i++; continue;
        }
        if word(start + 1, "includes") {
            includes.push(Include { owner: tokens[start].text, mixin: tokens[start + 2].text }); i = start + 3;
            if !word(i, ";") { fail("invalid includes declaration", i); } i++; continue;
        }
        // Keep unselected dictionaries/enums/typedefs opaque. Selected unsupported
        // types fail in type lowering rather than silently acquiring a wrong ABI.
        i = start; while i < end && !word(i, ";") { if word(i, "{") { i = balanced(i, "{", "}"); } else { i++; } }
        if i >= end { fail("unterminated IDL declaration", start); } i++;
    }
}
recursive fn inherits(owner: g::Text, target: g::Text, depth: i64 = 0) -> bool {
    if depth > 32 { fail("cyclic or excessive interface inheritance"); }
    if g::same(owner, target) { return true; } let at = interface_index(owner); if at < 0 { return false; }
    let parent = interfaces[at].base; if parent.len > 0 && inherits(parent, target, depth + 1) { return true; }
    for link in includes { if g::same(link.owner, owner) && inherits(link.mixin, target, depth + 1) { return true; } }
    return false;
}
fn type_from(first: i64, end: i64, alternative: g::Text = g::Text {}) -> Type {
    var begin = attributes(first); var finish = end; var result = Type {};
    if word(finish - 1, "?") { result.nullable = true; finish--; }
    if alternative.len > 0 {
        if !word(begin, "(") || !word(finish - 1, ")") { fail("narrowing requires a declared union", first); }
        var selected: i64 = -1;
        for offset in finish - begin { let at = begin + offset;
            if g::same(tokens[at].text, alternative) && (word(at - 1, "(") || word(at - 1, "or")) && (word(at + 1, "or") || word(at + 1, ")")) { selected = at; }
        }
        if selected < 0 { fail("requested narrowing is not a direct declared union alternative", first); }
        begin = selected; finish = selected + 1;
    }
    var text: u8[>..] = []; for i in finish - begin { if i > 0 { text.push(' '); } text.append(g::view(tokens[begin + i].text)); }
    result.name = g::store(text);
    if word(begin, "Promise") && word(begin + 1, "<") && word(finish - 1, ">") {
        if result.nullable { fail("nullable Promise is unsupported", first); }
        let inner = tokens[begin + 2].text;
        if finish - begin != 4 || (!g::eq(inner, "DOMString") && !g::eq(inner, "USVString") && !g::eq(inner, "ByteString")) { fail("first binding profile supports Promise of non-null text only", first); }
        result.kind = PROMISE; result.inner = inner; result.name = g::cat(g::store("Promise_"), inner); add_unique(promises, result.name); return result;
    }
    if g::eq(result.name, "undefined") || g::eq(result.name, "void") { result.kind = UNIT; }
    else if g::eq(result.name, "boolean") { result.kind = BOOL; }
    else if g::eq(result.name, "short") || g::eq(result.name, "unsigned short") || g::eq(result.name, "long") || g::eq(result.name, "unsigned long") { result.kind = INT; }
    else if g::eq(result.name, "double") || g::eq(result.name, "unrestricted double") { result.kind = FLOAT; }
    else if g::eq(result.name, "DOMString") || g::eq(result.name, "USVString") || g::eq(result.name, "ByteString") { result.kind = TEXT; }
    else {
        let found = interface_index(result.name);
        if found < 0 || interfaces[found].mixin { fail("unsupported selected IDL type (union, dictionary, enum, sequence, alias or unknown interface)", first); }
        result.kind = if interfaces[found].callback { CALLBACK } else { OBJECT }; add_unique(used, result.name);
        if result.kind == CALLBACK { add_unique(callbacks, result.name); }
    }
    if result.nullable && result.kind != TEXT && result.kind != OBJECT && result.kind != CALLBACK { fail("nullable scalar is unsupported in the first profile", first); }
    return result;
}
fn kind_name(kind: i32) -> const u8[:] { if kind == UNIT { return "void"; } if kind == BOOL { return "boolean"; } if kind == INT { return "integer"; } if kind == FLOAT { return "number"; } if kind == TEXT { return "text"; } if kind == CALLBACK { return "callback"; } if kind == PROMISE { return "promise"; } return "object"; }
fn plain_type(t: Type) -> g::Text {
    if t.kind == UNIT { return g::store("br::Unit"); } if t.kind == BOOL { return g::store("bool"); }
    if t.kind == FLOAT { return g::store("f64"); } if t.kind == TEXT { return g::store("br::Text"); }
    if t.kind == INT { return g::store(if g::eq(t.name, "short") { "i16" } else if g::eq(t.name, "unsigned short") { "u16" } else if g::eq(t.name, "long") { "i32" } else { "u32" }); }
    return t.name;
}
fn goose_type(t: Type) -> g::Text { let plain = plain_type(t); return if t.nullable { g::cat(g::store("br::Maybe<"), plain, g::store(">")) } else { plain }; }
fn seed(t: Type) -> g::Text {
    let plain = if t.kind == UNIT || t.kind >= TEXT { g::cat(plain_type(t), g::store(" {}")) } else if t.kind == BOOL { g::store("false") } else { g::store("0") };
    return if t.nullable { g::cat(goose_type(t), g::store(" { value: "), plain, g::store(" }")) } else { plain };
}
fn type_json(out: u8[>..]&, t: Type) {
    out.append("{\"kind\":"); json::format_string(out, kind_name(t.kind)); out.append(",\"name\":"); json::format_string(out, g::view(t.name)); format(out, ",\"nullable\":", t.nullable, "}");
}
// Inspect member shape without lowering unselected types.
fn shape(m: Member) -> g::Text, g::Text, i64, i64 {
    var i = attributes(m.first); if word(i, "readonly") { i++; }
    if word(i, "static") { return g::Text {}, g::Text {}, i, i; }
    if word(i, "attribute") { return g::store("attribute"), tokens[m.end - 1].text, i + 1, m.end - 1; }
    if word(i, "constructor") { return g::store("construct"), g::store("constructor"), i, i; }
    for p in m.end - i { if word(i + p, "(") { if p < 1 { return g::Text {}, g::Text {}, i, i; } return g::store("call"), tokens[i + p - 1].text, i, i + p - 1; } }
    return g::Text {}, g::Text {}, i, i;
}
fn parameters(m: Member, name_at: i64, arity: i64, selection: json::Node? = null, strict: bool = false) -> i64 {
    let start = arguments.len; var i = name_at + 2; var count: i64 = 0; var required: i64 = 0;
    while !word(i, ")") {
        let begin = i; var finish = i;
        while finish < m.end && !word(finish, ",") && !word(finish, ")") {
            if word(finish, "(") { finish = balanced(finish, "(", ")"); }
            else if word(finish, "[") { finish = balanced(finish, "[", "]"); }
            else if word(finish, "{") { finish = balanced(finish, "{", "}"); }
            else if word(finish, "<") { finish = balanced(finish, "<", ">"); }
            else { finish++; }
        }
        if finish >= m.end { fail("malformed operation arguments", begin); }
        var at = attributes(begin); let optional = word(at, "optional"); if optional { at++; } else { required++; }
        if count < arity {
            var stop = at; while stop < finish && !word(stop, "=") { stop++; }
            if stop - at < 2 { fail("unsupported selected parameter", at); }
            let key = g::number(count); let narrow, has_narrow = json::as_string(json::member(json::member(selection, "narrow"), g::view(key)));
            arguments.push(Arg { typ: type_from(at, stop - 1, if has_narrow { g::store(narrow) } else { g::Text {} }), optional: optional });
        }
        count++; i = finish; if word(i, ",") { i++; }
    }
    if arity < required || arity > count || (strict && arity != count) { fail("selected arity omits required arguments or exceeds declaration", name_at); }
    return start;
}
fn select(n: json::Node?) {
    keys(n, "|interface|member|kind|arity|name|cleanup|narrow|");
    let owner = string(n, "interface"); let member = string(n, "member"); let kind = string(n, "kind");
    let owner_at = interface_index(owner); if owner_at < 0 { fail("selected interface is not defined"); }
    if interfaces[owner_at].callback { fail("select operations on browser interfaces; callbacks use generated registration/dispatch helpers"); } add_unique(used, owner);
    if !g::eq(kind, "call") && !g::eq(kind, "get") && !g::eq(kind, "set") && !g::eq(kind, "construct") { fail("binding kind must be call/get/set/construct"); }
    var found: i64 = -1; var type_first: i64 = 0; var name_at: i64 = 0;
    for m, index in members {
        let mk, mn, a, b = shape(m);
        if !g::same(mn, member) || !inherits(owner, m.owner) { continue; }
        if (g::eq(kind, "get") || g::eq(kind, "set")) && !g::eq(mk, "attribute") { continue; }
        if g::eq(kind, "call") && !g::eq(mk, "call") { continue; } if g::eq(kind, "construct") && !g::eq(mk, "construct") { continue; }
        if found >= 0 { fail("overloaded selected member requires a future signature selector; refusing ambiguity", m.first); }
        found = index; type_first = a; name_at = b;
    }
    if found < 0 { fail("selected member was not found"); } let m = members[found];
    var binding = Binding { owner: owner, member: member, name: g::cat(owner, g::store("_"), kind, g::store("_"), member), kind: kind, result: Type {} };
    let alias, has_alias = json::as_string(json::member(n, "name")); if has_alias { binding.name = g::store(alias); }
    if !ident(binding.name) { fail("binding name must be an identifier"); }
    let cleanup, has_cleanup = json::as_string(json::member(n, "cleanup")); if has_cleanup { binding.cleanup = g::store(cleanup); }
    if (g::eq(kind, "get") || g::eq(kind, "set")) && (json::member(n, "narrow") != null || json::member(n, "arity") != null) { fail("attribute selection does not accept arity/narrow in this profile"); }
    if g::eq(kind, "get") { binding.result = type_from(type_first, name_at); }
    else if g::eq(kind, "set") {
        if word(attributes(m.first), "readonly") { fail("cannot generate setter for readonly attribute", m.first); }
        binding.first = arguments.len; binding.count = 1; arguments.push(Arg { typ: type_from(type_first, name_at) });
    } else {
        let arity, ok = json::as_i64(json::member(n, "arity")); if !ok || arity < 0 { fail("operation selection requires a nonnegative arity"); }
        let narrow = json::member(n, "narrow"); if narrow { var allowed: u8[>..] = []; allowed.push('|'); for j in arity { format(allowed, j, "|"); } keys(narrow, allowed); }
        binding.first = parameters(m, name_at, arity, n); binding.count = arity;
        binding.result = if g::eq(kind, "construct") { Type { kind: OBJECT, name: owner } } else { type_from(type_first, name_at) };
    }
    if binding.cleanup.len > 0 {
        if !g::eq(kind, "call") || binding.count != 2 || arguments[binding.first].typ.kind != TEXT || arguments[binding.first + 1].typ.kind != CALLBACK { fail("cleanup policy requires a text + callback operation"); }
        var exists = false; for candidate in members { let k, nm, a, b = shape(candidate); if g::eq(k, "call") && g::same(nm, binding.cleanup) && inherits(owner, candidate.owner) {
            if exists { fail("ambiguous cleanup method", candidate.first); } exists = true;
            let result = type_from(a, b); let at = parameters(candidate, b, 2);
            if result.kind != UNIT { fail("cleanup must return void", candidate.first); }
            for j in 2 { let expected = arguments[binding.first + j].typ; let actual = arguments[at + j].typ;
                if expected.kind != actual.kind || expected.nullable != actual.nullable || !g::same(expected.name, actual.name) { fail("cleanup signature does not match registration", candidate.first); }
            }
        } }
        if !exists { fail("cleanup method is not defined for selected receiver"); }
    }
    bindings.push(binding);
}
fn emit_decode(out: u8[>..]&, t: Type) {
    format(out, "    var result=br::Outcome<", g::view(goose_type(t)), "> { value: ", g::view(seed(t)), " };\n    result.status=br::host_bind_status(ticket);\n    if result.status==br::OK {\n");
    var target = g::store("result.value");
    if t.nullable { out.append("        result.value.has=!br::host_bind_null(ticket);\n        if result.value.has {\n"); target = g::store("result.value.value"); }
    if t.kind == TEXT { format(out, "        ", g::view(target), "=br::read_text(ticket,0);\n"); }
    else if t.kind == BOOL { format(out, "        ", g::view(target), "=br::host_bind_integer(ticket)!=0;\n"); }
    else if t.kind == INT { format(out, "        ", g::view(target), "=br::host_bind_integer(ticket) as ", g::view(plain_type(t)), ";\n"); }
    else if t.kind == FLOAT { format(out, "        ", g::view(target), "=br::host_bind_number(ticket);\n"); }
    else if t.kind >= OBJECT { format(out, "        ", g::view(target), ".handle=br::Handle { scope: br::host_bind_owner(ticket), id: br::host_bind_integer(ticket) };\n"); }
    if t.nullable { out.append("        }\n"); }
    out.append("    } else if result.status==br::FAILED { result.error=br::read_error(ticket); }\n    br::host_bind_drop(ticket); return result;\n}\n");
}
fn emit_arg(out: u8[>..]&, t: Type, index: i64) {
    var name = g::cat(g::store("arg"), g::number(index));
    if t.nullable { format(out, "    br::put_byte(packet,if ", g::view(name), ".has {1}else{0}); if ", g::view(name), ".has {\n"); name = g::cat(name, g::store(".value")); }
    if t.kind == TEXT { format(out, "    br::put_text(packet,", g::view(name), ");\n"); }
    else if t.kind >= OBJECT { format(out, "    br::put_handle(packet,", g::view(name), ".handle);\n"); }
    else if t.kind == FLOAT { format(out, "    br::put_number(packet,", g::view(name), ");\n"); }
    else if t.kind == BOOL { format(out, "    br::put_integer(packet,if ", g::view(name), " {1}else{0});\n"); }
    else { format(out, "    br::put_integer(packet,", g::view(name), " as i64);\n"); }
    if t.nullable { out.append("    }\n"); }
}
fn directory(path: const u8[:]) { for c, i in path { if c == '/' && i > 0 && !is_dir(path[..i]) && !make_dir(path[..i]) { fail("cannot create output directory"); } } if !is_dir(path) && !make_dir(path) { fail("cannot create output directory"); } }
fn write(dir: const u8[:], name: const u8[:], data: const u8[:]) { var path: u8[>..] = []; format(path, dir, "/", name); if !write_file_atomic(path, data) { fail("cannot write generated output"); } }
fn main() {
    let argv = args(); var out_dir: g::Text = g::Text {}; var config_path: g::Text = g::Text {}; var runtime_dir = g::store("bindings/runtime");
    var i: i64 = 1; while i < argv.len {
        if argv[i] == "--help" { print("Usage: gbind --idl FILE [--idl FILE ...] --select POLICY.json --out DIRECTORY [--runtime DIRECTORY]"); return; }
        if i + 1 >= argv.len { fail("option requires a value"); }
        if argv[i] == "--idl" { var bytes: u8[>..] = []; if !read_file(argv[i + 1], bytes) { fail("cannot read IDL source"); } files.push(File { name: g::store(argv[i + 1]), text: g::store(bytes) }); }
        else if argv[i] == "--select" { config_path = g::store(argv[i + 1]); }
        else if argv[i] == "--out" { out_dir = g::store(argv[i + 1]); }
        else if argv[i] == "--runtime" { runtime_dir = g::store(argv[i + 1]); }
        else { fail("unknown option"); } i += 2;
    }
    if files.len == 0 || config_path.len == 0 || out_dir.len == 0 { fail("--idl, --select and --out are required"); }
    for file in files.len { let first = tokens.len; lex(file); parse(first, tokens.len); }
    var config: u8[>..]         = []; if !read_file(g::view(config_path), config) { fail("cannot read selection policy"); }
    var doc:    json::Node[>..] = []; var decoded: u8[>..] = []; let root, error = json::parse(config, doc, decoded); if error.len > 0 { fail(error); }
    keys(root, "|version|namespace|roots|bindings|");
    let version, has_version = json::as_i64(json::member(root, "version")); if !has_version || version != 1 { fail("selection version must be 1"); }
    let ns = string(root, "namespace"); if !ident(ns) { fail("namespace must be an identifier"); }
    let selected = json::member(root, "bindings"); if !selected { fail("selection requires bindings array"); }
    array(selected);
    var child = selected.first; while child { select(child); child .= child.next; }
    let roots = json::member(root, "roots"); if roots { array(roots); child .= roots.first; while child {
        keys(child, "|interface|name|path|");
        let owner = string(child, "interface"); let name = string(child, "name"); let path = string(child, "path");
        if interface_index(owner) < 0 || !ident(name) || !ident(path) { fail("invalid root interface/name/path"); }
        add_unique(used, owner); bindings.push(Binding { owner: owner, member: path, name: name, kind: g::store("root"), result: Type { kind: OBJECT, name: owner }, root: path }); child .= child.next;
    } }
    if bindings.len == 0 { fail("no selected bindings"); }
    for binding, index in bindings { for prior in bindings[..index] { if g::same(prior.name, binding.name) { fail("duplicate generated binding name"); } } }
    // Resolve callback signatures before emitting any referenced interface types.
    for name in callbacks {
        var found: i64 = -1; for m, j in members { if g::same(m.owner, name) { if found >= 0 { fail("only single-method callback interfaces are supported", m.first); } found = j; } }
        if found < 0 { fail("callback interface has no operation"); } let m = members[found]; let kind, method, a, b = shape(m);
        if !g::eq(kind, "call") { fail("unsupported callback member", m.first); } let result = type_from(a, b); let first = parameters(m, b, 1, null, true);
        let event = arguments[first].typ; if result.kind != UNIT || event.kind != OBJECT || event.nullable { fail("callbacks require one non-null interface argument and void return", m.first); }
        callback_args.push(event);
    }
    // Complete base types needed for typed upcasts. Mixins supply members only.
    i = 0; while i < used.len { let at = interface_index(used[i]); if at >= 0 && interfaces[at].base.len > 0 { add_unique(used, interfaces[at].base); } i++; }
    var goose: u8[>..] = []; var js: u8[>..] = []; var manifest: u8[>..] = [];
    format(goose, "// Generated by gbind; browser handles are scope-owned, not resumable state.\nnamespace ", g::view(ns), ";\nimport browser_runtime;\nnamespace br = browser_runtime;\n");
    for name in used { reserve(name); format(goose, "struct ", g::view(name), " { handle:br::Handle=br::Handle{} }\n"); }
    for name in promises { reserve(name); reserve(g::cat(name, g::store("_poll"))); format(goose, "struct ", g::view(name), " { handle:br::Handle=br::Handle{} }\nfn ", g::view(name), "_poll(value:", g::view(name), ")->br::Outcome<br::Text> {\n    let ticket=br::host_bind_poll(value.handle.scope,value.handle.id);\n"); emit_decode(goose, Type { kind: TEXT, name: g::store("USVString") }); }
    for name in used { let at = interface_index(name); if at < 0 { fail("undefined inherited interface"); } var parent = interfaces[at].base; var depth: i64 = 0; while parent.len > 0 {
        if depth > 32 { fail("cyclic inheritance"); } reserve(g::cat(name, g::store("_as_"), parent)); format(goose, "fn ", g::view(name), "_as_", g::view(parent), "(value:", g::view(name), ")->", g::view(parent), " { ", g::view(parent), " { handle:value.handle } }\n");
        let base = interface_index(parent); if base < 0 { fail("undefined base interface"); } parent = interfaces[base].base; depth++;
    } }
    manifest.append("{\"format\":1,\"profile\":\"browser-bindings-v1\",\"sources\":[");
    for file, index in files { if index > 0 { manifest.push(','); } manifest.append("{\"file\":"); json::format_string(manifest, g::view(file.name)); manifest.append(",\"sha256\":"); json::format_string(manifest, sha256::hex(g::view(file.text))); manifest.push('}'); }
    manifest.append("],\"selectionSha256\":"); json::format_string(manifest, sha256::hex(config)); manifest.append(",\"callbacks\":[");
    for name, index in callbacks {
        reserve(g::cat(name, g::store("_KIND"))); reserve(g::cat(name, g::store("_callback"))); reserve(g::cat(g::store("dispatch_"), name));
        if index > 0 { manifest.push(','); }
        let event = callback_args[index];
        format(goose, "const ", g::view(name), "_KIND:i32=", index, ";\nfn ", g::view(name), "_callback(scope:br::Scope,code:i32)->br::Outcome<", g::view(name), "> {\n    let ticket=br::host_bind_callback(scope.id,", index, ",code);\n"); emit_decode(goose, Type { kind: CALLBACK, name: name });
        format(goose, "fn dispatch_", g::view(name), "<F>(scope:i64,id:i64,code:i32) { F(code,", g::view(event.name), " { handle:br::Handle{scope:scope,id:id} }); }\n");
        manifest.append("{\"name\":"); json::format_string(manifest, g::view(name)); format(manifest, ",\"kind\":", index, ",\"argument\":"); type_json(manifest, event); manifest.push('}');
    }
    manifest.append("],\"operations\":[");
    for binding, index in bindings {
        reserve(binding.name);
        if index > 0 { manifest.push(','); } format(manifest, "{\"id\":", index, ",\"owner\":"); json::format_string(manifest, g::view(binding.owner)); manifest.append(",\"member\":"); json::format_string(manifest, g::view(binding.member)); manifest.append(",\"name\":"); json::format_string(manifest, g::view(binding.name)); manifest.append(",\"kind\":"); json::format_string(manifest, g::view(binding.kind)); manifest.append(",\"cleanup\":"); json::format_string(manifest, g::view(binding.cleanup)); manifest.append(",\"result\":"); type_json(manifest, binding.result); manifest.append(",\"args\":[");
        for j in binding.count { if j > 0 { manifest.push(','); } type_json(manifest, arguments[binding.first + j].typ); } manifest.append("]}");
        format(goose, "fn ", g::view(binding.name), "(");
        if g::eq(binding.kind, "root") || g::eq(binding.kind, "construct") { goose.append("scope:br::Scope"); } else { format(goose, "receiver:", g::view(binding.owner)); }
        for j in binding.count { format(goose, ",arg", j, ":", g::view(goose_type(arguments[binding.first + j].typ))); }
        format(goose, ")->br::Outcome<", g::view(goose_type(binding.result)), "> {\n    var packet:u8[>..]=[];\n");
        for j in binding.count { emit_arg(goose, arguments[binding.first + j].typ, j); }
        format(goose, "    let ticket=br::host_bind_call(", index, ",", if g::eq(binding.kind, "root") || g::eq(binding.kind, "construct") { "scope.id,0" } else { "receiver.handle.scope,receiver.handle.id" }, ",packet);\n"); emit_decode(goose, binding.result);
    }
    manifest.append("]");
    // Read every output input before publishing anything; failed selections leave old outputs intact.
    var runtime_goose: u8[>..] = []; var runtime_js: u8[>..] = []; var path: u8[>..] = [];
    format(path, g::view(runtime_dir), "/browser_runtime.goose"); if !read_file(path, runtime_goose) { fail("cannot read Goose binding runtime"); } path.clear(); format(path, g::view(runtime_dir), "/browser-host.js"); if !read_file(path, runtime_js) { fail("cannot read JS binding runtime"); }
    var schema_input: u8[>..] = []; schema_input.append(goose); schema_input.append(manifest); schema_input.append(runtime_goose); schema_input.append(runtime_js);
    let schema = sha256::hex(schema_input); let schema_value = g::cat(g::store("0x"), g::store(schema[..15])); let schema_export = g::cat(ns, g::store("_binding_schema"));
    reserve(schema_export);
    format(goose, "export fn ", g::view(schema_export), "()->i64 {return ", g::view(schema_value), ";}\n");
    manifest.append(",\"schema\":"); json::format_string(manifest, schema); manifest.append(",\"schemaExport\":"); json::format_string(manifest, g::view(schema_export)); manifest.append(",\"schemaValue\":"); json::format_string(manifest, g::view(schema_value)); manifest.append("}\n");
    js.append("// Generated by gbind. Keep definition, runtime and Wasm in agreement.\nimport {createBrowserHost} from './browser-host.js';\nexport const definition="); js.append(manifest); js.append(";\nexport const createBindings=options=>createBrowserHost(definition,options);\n");
    directory(g::view(out_dir)); write(g::view(out_dir), "browser.goose", goose); write(g::view(out_dir), "bindings.js", js); write(g::view(out_dir), "manifest.json", manifest); write(g::view(out_dir), "browser_runtime.goose", runtime_goose); write(g::view(out_dir), "browser-host.js", runtime_js);
    print(bindings.len, " browser operations, ", callbacks.len, " callback signatures generated → ", g::view(out_dir));
}
