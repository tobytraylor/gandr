// Shared source-linked Markdown example verification for compiler and tooling.
namespace documentation;
import std;
import common;

fn fence_width(bytes: const u8[:]) -> i64 {
    if bytes.len < 3 || (bytes[0] != '`' && bytes[0] != '~') { return 0; }
    var n: i64 = 0; while n < bytes.len && bytes[n] == bytes[0] { n++; }
    return if n >= 3 { n } else { 0 };
}
recursive fn literal_code(id: i64, out: u8[>..]&, depth: i64 = 0) -> bool {
    if depth > 128 || id < 0 { return false; }
    let n = gs::nodes[id];
    if n.kind == gs::STRING || n.kind == gs::TEXT { out.append(gs::view(n.text)); return true; }
    if n.kind == gs::INTERPOLATION { return literal_code(n.a, out, depth + 1); }
    return false;
}
var code_nodes: i64[>..]      = [];
var languages:  gs::Text[>..] = [];
var labels:     gs::Text[>..] = [];
fn attribute(id: i64, name: const u8[:]) -> gs::Text {
    var edge = gs::nodes[id].attrs.head; while edge >= 0 { let n = gs::nodes[gs::edges[edge].value]; if gs::eq(n.text, name) && n.a >= 0 && gs::nodes[n.a].kind == gs::STRING { return gs::nodes[n.a].text; } edge = gs::edges[edge].next; } return gs::Text {};
}
recursive fn collect(id: i64, out: gs::Text[>..]&, depth: i64 = 0, label: gs::Text = gs::Text {}) {
    if depth > 128 || id < 0 { gs::fail("documentation example expansion is recursive or too deep"); }
    let n = gs::nodes[id];
    if n.kind == gs::ELEMENT && gs::eq(n.text, "code") {
        var code: u8[>..] = []; var edge = n.list.head;
        while edge >= 0 { if !literal_code(gs::edges[edge].value, code) { gs::fail("documentation code must be literal source"); } edge = gs::edges[edge].next; }
        out.push(gs::store(code)); code_nodes.push(id);
        let style = attribute(id, "class"); let bytes = gs::view(style); let start = find(bytes, "language-");
        languages.push(if start >= 0 { gs::store(bytes[start + 9..]) } else { gs::store("text") }); labels.push(label); return;
    }
    if n.kind == gs::ELEMENT {
        let component = gs::component_index(n.text);
        if component >= 0 { collect(gs::components[component].tree, out, depth + 1, label); return; }
    }
    var current = label; var edge = n.list.head;
    while edge >= 0 {
        let child = gs::edges[edge].value;
        if gs::nodes[child].kind == gs::ELEMENT && gs::eq(gs::nodes[child].text, "p") && gs::eq(attribute(child, "class"), "example-filename") {
            var text: u8[>..] = []; var item = gs::nodes[child].list.head;
            while item >= 0 { literal_code(gs::edges[item].value, text); item = gs::edges[item].next; } current = gs::store(text);
        }
        collect(child, out, depth + 1, current); edge = gs::edges[edge].next;
    }
}
fn component_code(name: gs::Text) -> gs::Text[>..] {
    let component = gs::component_index(name);
    if component < 0 { gs::fail(gs::view(gs::cat(gs::store("unknown documentation example: "), name))); }
    languages.clear(); labels.clear(); code_nodes.clear(); var result: gs::Text[>..] = []; collect(gs::components[component].tree, result);
    if result.len == 0 { let source = gs::component_index(attribute(gs::components[component].tree, "data-example-player")); if source >= 0 { collect(gs::components[source].tree, result); } }
    if result.len == 0 { gs::fail("documentation example has no literal code"); }
    return result;
}
fn same_code(a: const u8[:], b: const u8[:]) -> bool {
    // A Markdown closing fence needs a separating newline even for a source
    // file without one. No other whitespace or token normalization is allowed.
    let x = if a.len > 0 && a[a.len - 1] == '\n' { a[..a.len - 1] } else { a };
    let y = if b.len > 0 && b[b.len - 1] == '\n' { b[..b.len - 1] } else { b };
    return x == y;
}

fn use_authored_code(name: gs::Text, body: const gs::Text[:], file: gs::Text, source: gs::Text, pos: i64) {
    let previous = component_code(name); if previous.len != body.len { gs::fail("documentation code count changed"); }
    for text, i in body {
        let literal = gs::node(gs::Node { kind: gs::STRING, text: text, file: file, source_text: source, pos: pos });
        let interpolation = gs::node(gs::Node { kind: gs::INTERPOLATION, a: literal, file: file, source_text: source, pos: pos });
        var children = gs::List {}; gs::append(children, interpolation); gs::nodes[code_nodes[i]].list = children;
    }
}
