// Presentation lexer, not a parser or a statement of supported language features.
namespace syntax;
import std;

const GOOSE: i32 = 1; const GSX: i32 = 2; const MARKDOWN: i32 = 3; const CSS: i32 = 4;
const TSX: i32 = 5; const RUST: i32 = 6;
fn language(name: const u8[:]) -> i32 {
    if name == "goose" { return GOOSE; }
    if name == "gsx" || name == "g+" || name == "gandr" { return GSX; }
    if name == "md" || name == "markdown" { return MARKDOWN; }
    if name == "css" { return CSS; }
    if name == "tsx" { return TSX; }
    if name == "rust" { return RUST; }
    return 0;
}
fn language_class(names: const u8[:]) -> i32 {
    var i: i64 = 0;
    while i < names.len {
        while i < names.len && names[i] <= 32 { i++; }
        let start = i;
        while i < names.len && names[i] > 32 { i++; }
        let name = names[start..i];
        if starts_with(name, "language-") { return language(name[9..]); }
    }
    return 0;
}
fn escaped(out: u8[>..]&, text: const u8[:]) {
    var start: i64 = 0; var i: i64 = 0;
    while i < text.len {
        let c = text[i];
        if c == '&' || c == '<' || c == '>' {
            if i > start { out.append(text[start..i]); }
            if c == '&' { out.append("&amp;"); }
            else if c == '<' { out.append("&lt;"); }
            else { out.append("&gt;"); }
            i++; start = i;
        } else { i++; }
    }
    if start < text.len { out.append(text[start..]); }
}
fn token(out: u8[>..]&, text: const u8[:], kind: const u8[:], emit: bool = true) {
    if !emit { return; }
    if kind.len > 0 { format(out, "<span class=\"syntax-", kind, "\">"); }
    escaped(out, text);
    if kind.len > 0 { out.append("</span>"); }
}
fn alpha(c: u8) -> bool { c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') }
fn digit(c: u8) -> bool { c >= '0' && c <= '9' }
fn name_char(c: u8) -> bool { alpha(c) || digit(c) }
fn name_kind(name: const u8[:], lang: i32) -> const u8[:] {
    if lang == TSX {
        for word in ["import", "from", "export", "const", "let", "var", "function", "return", "if", "else", "for", "of", "await", "async", "new", "interface", "type", "as", "extends"] { if name == word { return "keyword"; } }
        if name == "true" || name == "false" || name == "null" || name == "undefined" { return "literal"; }
        return "";
    }
    if lang == RUST {
        for word in ["use", "let", "mut", "move", "fn", "return", "pub", "impl", "trait", "struct", "enum", "match", "if", "else", "for", "in", "where", "async", "await", "mod", "const"] { if name == word { return "keyword"; } }
        if name == "true" || name == "false" { return "literal"; }
        if name.len > 0 && name[0] >= 'A' && name[0] <= 'Z' { return "type"; }
        return "";
    }
    for word in ["signal", "effect", "cleanup", "fn", "let", "var", "const", "return", "from", "if", "else", "for", "in", "while", "break", "continue", "struct", "enum", "namespace", "import", "extern", "recursive", "match", "case", "default", "as", "is", "typeof", "sizeof", "alignof", "defer", "await", "async", "server", "action", "yield"] {
        if name == word { return "keyword"; }
    }
    if name == "true" || name == "false" || name == "null" { return "literal"; }
    for word in ["bool", "u8", "u16", "u32", "u64", "i8", "i16", "i32", "i64", "f32", "f64", "void", "string"] {
        if name == word { return "type"; }
    }
    if name.len > 0 && name[0] >= 'A' && name[0] <= 'Z' { return "type"; }
    return "";
}
// Collect through the same lexical walk used to render source. This keeps
// declarations in strings/comments and child text out of navigation metadata.
fn definition_exists(definitions: const u8[:], name: const u8[:]) -> bool {
    var at: i64 = 0;
    while at < definitions.len { let start = at; while at < definitions.len && definitions[at] != '\n' { at++; } if definitions[start..at] == name { return true; } at++; }
    return false;
}
fn declaration_names(out: u8[>..]&, text: const u8[:]) {
    scan(out, text, 0, 0, GSX, false, [], "", 0, [], "", "", [], true);
}
fn quoted_end(text: const u8[:], start: i64) -> i64 {
    let quote = text[start];
    let triple = start + 2 < text.len && text[start + 1] == quote && text[start + 2] == quote;
    var i = start + (if triple { 3 } else { 1 });
    while i < text.len {
        if text[i] == '\\' { i = min(i + 2, text.len); continue; }
        if text[i] == quote {
            if !triple { return i + 1; }
            if i + 2 < text.len && text[i + 1] == quote && text[i + 2] == quote { return i + 3; }
        }
        i++;
    }
    return i;
}
fn tag_start(text: const u8[:], pos: i64, mode: i32) -> bool {
    if mode == 2 { return true; }
    if text[pos + 1] == '/' { return false; }
    // Distinguish an expression-start tag from a compact comparison such as a<b.
    var previous = pos - 1;
    while previous >= 0 && text[previous] <= 32 { previous--; }
    if previous < 0 { return true; }
    for c in ['(', '[', '{', '=', ':', '?', ',', ';', '&', '|'] { if text[previous] == c { return true; } }
    if text[previous] == '>' && previous > 0 && text[previous - 1] == '=' { return true; }
    let end = previous + 1;
    while previous >= 0 && name_char(text[previous]) { previous--; }
    let word = text[previous + 1..end]; return word == "return" || word == "yield";
}
// mode 0: code, 1: code inside braces, 2: GSX child text, 3: tag attributes.
// Each recursive scan returns after its closing delimiter. Every byte is emitted once.
recursive fn scan(out: u8[>..]&, text: const u8[:], start: i64, mode: i32, lang: i32, links: bool = false, definitions: const u8[:] = [], target: const u8[:] = "/source/components", depth: i64 = 0, fallback: const u8[:] = [], fallback_target: const u8[:] = "/source/components", prefix: const u8[:] = "", source_map: const u8[:] = [], collect: bool = false) -> i64 {
    if depth > 128 { if !collect { escaped(out, text[start..]); } return text.len; }
    var i = start;
    while i < text.len {
        let begin = i; let c = text[i];
        if (links || collect) && mode == 0 && c == 'f' && starts_with(text[i..], "fn ") && (i == 0 || text[i - 1] == '\n') {
            let def_start = i + 3; var def_end = def_start;
            while def_end < text.len && name_char(text[def_end]) { def_end++; }
            var open = def_end; while open < text.len && (text[open] == ' ' || text[open] == '\t') { open++; }
            if def_end > def_start && open < text.len && text[open] == '(' {
                if collect { out.append(text[def_start..def_end]); out.push('\n'); }
                else if definition_exists(definitions, text[def_start..def_end]) { format(out, "<a id=\"component-", prefix, text[def_start..def_end], "\"></a>"); }
            }
        }
        if (mode == 0 || mode == 1) && i + 1 < text.len && c == '/' && text[i + 1] == '/' {
            i += 2; while i < text.len && text[i] != '\n' { i++; }
            token(out, text[begin..i], "comment", !collect); continue;
        }
        if (mode == 0 || mode == 1) && i + 1 < text.len && c == '/' && text[i + 1] == '*' {
            i += 2; var nesting: i64 = 1;
            while i < text.len && nesting > 0 {
                if i + 1 < text.len && text[i] == '/' && text[i + 1] == '*' { nesting++; i += 2; }
                else if i + 1 < text.len && text[i] == '*' && text[i + 1] == '/' { nesting--; i += 2; }
                else { i++; }
            }
            token(out, text[begin..i], "comment", !collect); continue;
        }
        if mode != 2 && (c == '"' || c == 39) {
            i = quoted_end(text, i); token(out, text[begin..i], "string", !collect); continue;
        }
        if c == '{' {
            token(out, text[i..i + 1], "punctuation", !collect); i = scan(out, text, i + 1, 1, lang, links, definitions, target, depth + 1, fallback, fallback_target, prefix, source_map, collect); continue;
        }
        if c == '}' && mode == 1 { token(out, text[i..i + 1], "punctuation", !collect); return i + 1; }
        if mode == 3 && c == '>' { token(out, text[i..i + 1], "punctuation", !collect); return scan(out, text, i + 1, 2, lang, links, definitions, target, depth + 1, fallback, fallback_target, prefix, source_map, collect); }
        if mode == 3 && c == '/' && i + 1 < text.len && text[i + 1] == '>' { token(out, text[i..i + 2], "punctuation", !collect); return i + 2; }
        if (lang == GSX || lang == TSX) && mode != 3 && c == '<' && i + 1 < text.len && (alpha(text[i + 1]) || text[i + 1] == '/' || text[i + 1] == '>') && tag_start(text, i, mode) {
            let closing = text[i + 1] == '/';
            i += if closing { 2 } else { 1 };
            token(out, text[begin..i], "punctuation", !collect); let name = i;
            while i < text.len && (name_char(text[i]) || text[i] == '.' || text[i] == '-' || text[i] == ':') { i++; }
            let component = name < i && text[name] >= 'A' && text[name] <= 'Z';
            let local = links && component && definition_exists(definitions, text[name..i]);
            let shared = links && !local && component && definition_exists(fallback, text[name..i]);
            let mapped = links && !local && source_map.len > 0 && source_map_link(out, source_map, text[name..i]);
            let known = links && (local || shared || mapped);
            if known && !mapped { format(out, "<a class=\"source-component-link\" href=\"", if local { target } else { fallback_target }, "#component-", if local { prefix } else { "" }, text[name..i], "\">"); }
            token(out, text[name..i], if component { "component" } else { "tag" }, !collect);
            if known { out.append("</a>"); }
            if closing {
                while i < text.len && text[i] != '>' { if !collect { escaped(out, text[i..i + 1]); } i++; }
                if i < text.len { token(out, text[i..i + 1], "punctuation", !collect); i++; }
                if mode == 2 { return i; }
            } else { i = scan(out, text, i, 3, lang, links, definitions, target, depth + 1, fallback, fallback_target, prefix, source_map, collect); }
            continue;
        }
        if mode == 2 { if !collect { escaped(out, text[i..i + 1]); } i++; continue; }
        if alpha(c) {
            i++; while i < text.len && (name_char(text[i]) || (mode == 3 && text[i] == '-')) { i++; }
            let name = text[begin..i]; var kind = name_kind(name, lang);
            if mode == 3 { kind = "attribute"; }
            else if kind.len == 0 {
                var next = i; while next < text.len && text[next] <= 32 { next++; }
                if next < text.len && (text[next] == '(' || (lang == RUST && text[next] == '!')) { kind = "function"; }
            }
            token(out, name, kind, !collect); continue;
        }
        if digit(c) {
            i++; while i < text.len && (name_char(text[i]) || (text[i] == '.' && i + 1 < text.len && digit(text[i + 1]))) { i++; }
            token(out, text[begin..i], "number", !collect); continue;
        }
        var kind: const u8[:] = "";
        for p in ["=", "+", "-", "*", "/", "!", "<", ">", "?", "|", "&", "%", "^"] { if text[i..i + 1] == p { kind = "operator"; } }
        for p in ["(", ")", "[", "]", "}", ";", ",", ":", "."] { if text[i..i + 1] == p { kind = "punctuation"; } }
        token(out, text[i..i + 1], kind, !collect); i++;
    }
    return i;
}
fn css_name_char(c: u8) -> bool { return alpha(c) || digit(c) || c == '-' || c == '_'; }
fn css_hex(c: u8) -> bool { return digit(c) || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F'); }
fn css(out: u8[>..]&, text: const u8[:]) {
    var i: i64 = 0; var in_rule = false;
    while i < text.len {
        let begin = i; let c = text[i];
        if i + 1 < text.len && c == '/' && text[i + 1] == '*' {
            i += 2; while i + 1 < text.len && !(text[i] == '*' && text[i + 1] == '/') { i++; }
            if i + 1 < text.len { i += 2; }
            token(out, text[begin..i], "comment"); continue;
        }
        if c == '"' || c == 39 { i = quoted_end(text, i); token(out, text[begin..i], "string"); continue; }
        if c == '{' { in_rule = true; token(out, text[begin..begin + 1], "punctuation"); i++; continue; }
        if c == '}' { in_rule = false; token(out, text[begin..begin + 1], "punctuation"); i++; continue; }
        if !in_rule && c == '@' {
            i++; while i < text.len && css_name_char(text[i]) { i++; }
            token(out, text[begin..i], "keyword"); continue;
        }
        if !in_rule {
            // Keep the selector as one readable token, including combinators
            // and whitespace, while comments/strings remain independently
            // highlighted above.
            while i < text.len && text[i] != '{' && text[i] != '}' && text[i] != '@' && !(i + 1 < text.len && text[i] == '/' && text[i + 1] == '*') && text[i] != '"' && text[i] != 39 { i++; }
            if i > begin { token(out, text[begin..i], "selector"); }
            continue;
        }
        if c == '@' {
            i++; while i < text.len && css_name_char(text[i]) { i++; }
            token(out, text[begin..i], "keyword"); continue;
        }
        if c == '#' && i + 1 < text.len && css_hex(text[i + 1]) {
            i++; while i < text.len && css_hex(text[i]) { i++; }
            token(out, text[begin..i], "literal"); continue;
        }
        if alpha(c) || c == '-' {
            i++; while i < text.len && css_name_char(text[i]) { i++; }
            var next = i; while next < text.len && text[next] <= 32 { next++; }
            token(out, text[begin..i], if next < text.len && text[next] == ':' { "property" } else { "value" }); continue;
        }
        if digit(c) {
            i++; while i < text.len && (digit(text[i]) || text[i] == '.' || alpha(text[i]) || text[i] == '%') { i++; }
            token(out, text[begin..i], "number"); continue;
        }
        var kind: const u8[:] = "";
        for p in [":", ";", ",", "(", ")", "[", "]"] { if text[begin..begin + 1] == p { kind = "punctuation"; } }
        token(out, text[begin..begin + 1], kind); i++;
    }
}
recursive fn code(out: u8[>..]&, text: const u8[:], lang: i32) {
    if lang == GOOSE || lang == GSX || lang == TSX || lang == RUST { scan(out, text, 0, 0, lang); }
    else if lang == MARKDOWN { markdown(out, text); }
    else if lang == CSS { css(out, text); }
    else { escaped(out, text); }
}
// GSX source display variant: link only known shared component uses. The
// inserted anchors are outside the syntax token, so textContent remains the
// exact authored bytes.
fn code_links(out: u8[>..]&, text: const u8[:], lang: i32, definitions: const u8[:], target: const u8[:] = "/source/components") {
    if lang == GSX { var names: u8[>..] = []; declaration_names(names, definitions); scan(out, text, 0, 0, GSX, true, names, target); }
    else { code(out, text, lang); }
}
// Route Source variant: resolve definitions in the displayed file first, then
// fall back to shared components. `prefix` makes anchors unique across the
// page/layout source chain while preserving the shared component URL.
fn code_links_with_fallback(out: u8[>..]&, text: const u8[:], lang: i32, definitions: const u8[:], target: const u8[:], fallback: const u8[:], fallback_target: const u8[:], prefix: const u8[:]) {
    if lang == GSX { var names: u8[>..] = []; var shared: u8[>..] = []; declaration_names(names, definitions); declaration_names(shared, fallback); scan(out, text, 0, 0, GSX, true, names, target, 0, shared, fallback_target, prefix); }
    else { code(out, text, lang); }
}
// Resolve a component against a route's exact captured imported-source map.
// Each line is Name|target|anchor-prefix. A name is usable only when it occurs
// once in the map, avoiding arbitrary same-name matches across a closure.
fn source_map_link(out: u8[>..]&, map: const u8[:], name: const u8[:]) -> bool {
    var i: i64 = 0; var matches: i64 = 0;
    while i < map.len {
        let line = i; while i < map.len && map[i] != '\n' { i++; }
        let end = i; let first = find(map[line..end], "|");
        if first >= 0 && map[line..line + first] == name {
            let second = find(map[line + first + 1..end], "|");
            if second >= 0 { matches++; }
        }
        i++;
    }
    if matches != 1 { return false; }
    i = 0;
    while i < map.len {
        let line = i; while i < map.len && map[i] != '\n' { i++; }
        let end = i; let first = find(map[line..end], "|");
        if first >= 0 && map[line..line + first] == name {
            let second = find(map[line + first + 1..end], "|");
            if second >= 0 { out.append("<a class=\"source-component-link\" href=\""); escaped(out, map[line + first + 1..line + first + 1 + second]); out.append("#component-"); escaped(out, map[line + first + second + 2..end]); escaped(out, name); out.append("\">"); return true; }
        }
        i++;
    }
    return false;
}
fn code_links_with_sources(out: u8[>..]&, text: const u8[:], lang: i32, definitions: const u8[:], target: const u8[:], fallback: const u8[:], fallback_target: const u8[:], prefix: const u8[:], source_map: const u8[:]) {
    if lang == GSX { var names: u8[>..] = []; var shared: u8[>..] = []; declaration_names(names, definitions); declaration_names(shared, fallback); scan(out, text, 0, 0, GSX, true, names, target, 0, shared, fallback_target, prefix, source_map); }
    else { code(out, text, lang); }
}
recursive fn markdown(out: u8[>..]&, text: const u8[:]) {
    var i: i64 = 0; var fence: u8 = 0; var width: i64 = 0; var lang: i32 = 0; var body: i64 = 0;
    while i < text.len {
        let line = i; while i < text.len && text[i] != '\n' { i++; }
        if i < text.len { i++; }
        var start = line; while start < min(line + 3, i) && text[start] == ' ' { start++; }
        var end = start;
        if start < i && (text[start] == '`' || text[start] == '~') {
            while end < i && text[end] == text[start] { end++; }
        }
        if fence == 0 && end - start >= 3 {
            token(out, text[line..i], "fence"); fence = text[start]; width = end - start;
            var name = end; while name < i && text[name] == ' ' { name++; }
            var stop = name; while stop < i && text[stop] > 32 { stop++; }
            lang = language(text[name..stop]); if lang == MARKDOWN { lang = 0; } body = i;
        } else if fence != 0 {
            var tail = end; while tail < i && text[tail] <= 32 { tail++; }
            if end - start >= width && text[start] == fence && tail == i {
                code(out, text[body..line], lang); token(out, text[line..i], "fence"); fence = 0;
            }
        } else {
            token(out, text[line..i], if start < i && text[start] == '#' { "heading" } else { "" });
        }
    }
    if fence != 0 { code(out, text[body..], lang); }
}
