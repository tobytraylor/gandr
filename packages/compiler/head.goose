// Static document-head declarations. No head nodes or bindings enter the body.
namespace gs;
import std;
import common;

struct HeadMeta { attr: Text, key: Text, content: Text }
var has_head_title: bool          = false;
var head_title:     Text          = Text {};
var head_metas:     HeadMeta[>..] = [];

fn head_literal(id: i64) -> Text {
    let n = nodes[id];
    if n.kind != STRING { fail("document head values currently require literal strings; reactive head values are not implemented yet"); }
    return n.text;
}
fn lower_head(id: i64) -> bool {
    let n = nodes[id];
    if eq(n.text, "Title") {
        if n.attrs.count > 0 { fail("Title currently accepts static text children only, without attributes"); }
        var text: u8[>..] = []; var child = n.list.head;
        while child >= 0 {
            let c = nodes[edges[child].value];
            if c.kind == TEXT { text.append(view(c.text)); }
            else if c.kind == INTERPOLATION { text.append(view(head_literal(c.a))); }
            else { fail("Title currently accepts static text or literal string children only"); }
            child = edges[child].next;
        }
        head_title = store(text); has_head_title = true; return true;
    }
    if !eq(n.text, "Meta") { return false; }
    if n.list.count > 0 { fail("Meta is a void head component and cannot have children"); }
    var attr = Text {}; var key = Text {}; var content = Text {}; var has_content = false;
    var cursor = n.attrs.head;
    while cursor >= 0 {
        let a = nodes[edges[cursor].value]; let value = head_literal(a.a);
        if eq(a.text, "name") || eq(a.text, "property") {
            if attr.len > 0 { fail("Meta requires exactly one identity attribute: name or property"); }
            attr = a.text; key = value;
        } else if eq(a.text, "content") { content = value; has_content = true; }
        else { fail("Meta currently supports only static name/property and content attributes"); }
        cursor = edges[cursor].next;
    }
    if attr.len == 0 || key.len == 0 || !has_content { fail("Meta requires a nonempty name or property and a content string"); }
    for old, i in head_metas {
        if same(old.attr, attr) && same(old.key, key) {
            head_metas[i].content = content; return true;
        }
    }
    head_metas.push(HeadMeta { attr: attr, key: key, content: content }); return true;
}
fn head_markup() -> Text {
    var out: u8[>..] = [];
    if has_head_title { format(out, "<title>", view(html_escape(head_title)), "</title>"); }
    for meta in head_metas {
        let key = html_escape(meta.key, true); let content = html_escape(meta.content, true);
        format(out, "<meta ", view(meta.attr), "=\"", view(key), "\" content=\"", view(content), "\">");
    }
    return store(out);
}
