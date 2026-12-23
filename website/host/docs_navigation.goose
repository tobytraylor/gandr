// Document presentation: derive an outline from actual rendered headings.
namespace docs_navigation;
import std;
struct Text { start: i64, size: i64 }
struct Heading { level: i64, id: Text, label: Text }
fn store(arena: u8[>..]&, text: const u8[:]) -> Text { let start = arena.len; arena.append(text); return Text { start: start, size: text.len }; }
fn view(arena: const u8[:], text: Text) -> const u8[:] { return arena[text.start..text.start + text.size]; }
fn space(c: u8) -> bool { c == ' ' || c == '\n' || c == '\r' || c == '\t' }
fn attribute(tag: const u8[:], name: const u8[:], out: u8[>..]&) -> bool {
    out.clear(); var i: i64 = 0;
    while i < tag.len {
        if !space(tag[i]) { i++; continue; } while i < tag.len && space(tag[i]) { i++; }
        let start = i; while i < tag.len && !space(tag[i]) && tag[i] != '=' && tag[i] != '>' { i++; }
        let end = i; while i < tag.len && space(tag[i]) { i++; }
        if i >= tag.len || tag[i] != '=' { continue; } i++; while i < tag.len && space(tag[i]) { i++; }
        if i >= tag.len || (tag[i] != '"' && tag[i] != '\'') { continue; }
        let quote = tag[i]; i++; let value = i; while i < tag.len && tag[i] != quote { i++; }
        if tag[start..end] == name { out.append(tag[value..i]); return true; } if i < tag.len { i++; }
    }
    return false;
}
fn element(html: const u8[:], tag: const u8[:], name: const u8[:], value: const u8[:]) -> i64 {
    var open: u8[>..] = []; format(open, "<", tag); var i: i64 = 0;
    while i < html.len {
        if !starts_with(html[i..], open) { i++; continue; }
        let after = i + open.len; if after >= html.len || (!space(html[after]) && html[after] != '>') { i++; continue; }
        let length = find(html[i..], ">"); if length < 0 { return -1; }
        var found: u8[>..] = []; if attribute(html[i..i + length], name, found) && found == value { return i; } i += length + 1;
    }
    return -1;
}
fn plain(out: u8[>..]&, html: const u8[:]) {
    var tag = false; var pending = false;
    for c in html {
        if c == '<' { tag = true; continue; } if tag { if c == '>' { tag = false; } continue; }
        if space(c) { pending = out.len > 0; continue; } if pending { out.push(' '); pending = false; } out.push(c);
    }
}
fn slug(out: u8[>..]&, label: const u8[:]) {
    var separator = false;
    for raw in label {
        let c = if raw >= 'A' && raw <= 'Z' { raw + 32 } else { raw };
        if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') {
            if separator && out.len > 0 { out.push('-'); } out.push(c); separator = false;
        } else { separator = true; }
    }
    if out.len == 0 { out.append("section"); }
}
fn used(arena: const u8[:], ids: const Text[:], id: const u8[:]) -> bool { for value in ids { if view(arena, value) == id { return true; } } return false; }
fn open_docs_groups(out: u8[>..]&, html: const u8[:]) {
    let start = element(html, "aside", "class", "docs-sidebar");
    if start < 0 { out.append(html); return; }
    let relative = find(html[start..], "</aside>");
    if relative < 0 { out.append(html); return; }
    let end = start + relative;
    var cursor: i64 = 0; var i = start;
    while i < end {
        if !starts_with(html[i..], "<details ") && !starts_with(html[i..], "<details>") { i++; continue; }
        let length = find(html[i..], ">"); if length < 0 { break; }
        let close = i + length;
        if find(html[i..close], " open") < 0 {
            out.append(html[cursor..close]); out.append(" open"); cursor = close;
        }
        i = close + 1;
    }
    out.append(html[cursor..]);
}
fn sidebar_marked(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    let start = element(html, "aside", "class", "docs-sidebar"); if start < 0 { out.append(html); return; }
    let relative = find(html[start..], "</aside>"); if relative < 0 { out.append(html); return; } let end = start + relative;
    let current = if path.len > 1 && path[path.len - 1] == '/' { path[..path.len - 1] } else { path };
    let reference = current == "/reference" || starts_with(current, "/reference/");
    var cursor: i64 = 0; var i = start;
    while i < end {
        if !starts_with(html[i..], "<a ") { i++; continue; }
        let length = find(html[i..], ">"); if length < 0 { break; } let close = i + length;
        var href: u8[>..] = []; var classes: u8[>..] = []; attribute(html[i..close], "href", href); attribute(html[i..close], "class", classes);
        let tab = classes == "docs-tab";
        let selected = if tab { href == (if reference { "/reference" } else { "/learn" }) } else { href == current };
        if selected { out.append(html[cursor..close]); format(out, " aria-current=\"", if tab { "true" } else { "page" }, "\""); cursor = close; }
        i = close + 1;
    }
    out.append(html[cursor..]);
}
fn sidebar(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    var expanded: u8[>..] = []; open_docs_groups(expanded, html); sidebar_marked(out, expanded, path);
}
fn decorate_body(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    let article = element(html, "article", "class", "docs-content");
    if article < 0 || element(html, "nav", "id", "docs-outline") < 0 { out.append(html); return; }
    let relative = find(html[article..], "</article>"); if relative < 0 { out.append(html); return; } let end = article + relative;
    var arena: u8[>..] = []; var ids: Text[>..] = []; var i: i64 = 0;
    while i < html.len {
        if html[i] != '<' { i++; continue; } let length = find(html[i..], ">"); if length < 0 { break; }
        var id: u8[>..] = []; if attribute(html[i..i + length], "id", id) { ids.push(store(arena, id)); } i += length + 1;
    }
    var headings: Heading[>..] = []; var numbered: u8[>..] = []; var cursor: i64 = 0; i = article;
    while i + 3 < end {
        if html[i] != '<' || html[i + 1] != 'h' || html[i + 2] < '1' || html[i + 2] > '3' || (html[i + 3] != '>' && !space(html[i + 3])) { i++; continue; }
        let level = (html[i + 2] - '0') as i64; let length = find(html[i..], ">"); if length < 0 { break; } let close = i + length;
        var closing: u8[>..] = []; format(closing, "</h", level, ">"); let finish = find(html[close + 1..end], closing); if finish < 0 { break; }
        var label:   u8[>..] = []; plain(label, html[close + 1..close + 1 + finish]); if label.len == 0 { label.append("Section"); }
        var id:      u8[>..] = [];
        if !attribute(html[i..close], "id", id) {
            var base: u8[>..] = []; slug(base, label); id.append(base); var suffix: i64 = 2;
            while used(arena, ids, id) { id.clear(); format(id, base, "-", suffix); suffix++; }
            ids.push(store(arena, id)); numbered.append(html[cursor..close]); format(numbered, " id=\"", id, "\""); cursor = close;
        }
        headings.push(Heading { level: level, id: store(arena, id), label: store(arena, label) }); i = close + 1 + finish + closing.len;
    }
    numbered.append(html[cursor..]);
    let at = element(numbered, "nav", "id", "docs-outline"); let opened = at + find(numbered[at..], ">") + 1;
    let closed = opened + find(numbered[opened..], "</nav>");
    var outline: u8[>..] = []; outline.append(numbered[at..opened]); outline.append("<ol class=\"docs-outline-list\">");
    for heading in headings { format(outline, "<li class=\"toc-level-", heading.level, "\"><a href=\"#", view(arena, heading.id), "\">", view(arena, heading.label), "</a></li>"); }
    outline.append("</ol></nav>");
    var linked: u8[>..] = []; linked.append(numbered[..at]); linked.append(outline); linked.append(numbered[closed + 6..]);
    let layout = "class=\"container docs-layout\""; let at_layout = find(linked, layout); var themed: u8[>..] = [];
    if at_layout >= 0 {
        themed.append(linked[..at_layout]); themed.append(if path == "/reference" || starts_with(path, "/reference/") { "class=\"container docs-layout reference-docs\"" } else { "class=\"container docs-layout learn-docs\"" }); themed.append(linked[at_layout + layout.len..]);
    } else { themed.append(linked); }
    sidebar(out, themed, path);
}

// Select the docs section in the primary navigation. The sidebar contains only
// its topic tree; all destinations remain ordinary server-rendered links.
fn primary_nav(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    if !(path == "/learn" || starts_with(path, "/learn/") || path == "/reference" || starts_with(path, "/reference/")) { out.append(html); return; }
    let reference = path == "/reference" || starts_with(path, "/reference/");
    let start = element(html, "div", "class", "nav-links");
    if start < 0 { out.append(html); return; }
    let close = find(html[start..], "</div>"); if close < 0 { out.append(html); return; }
    let end = start + close; var cursor: i64 = 0; var at = start;
    while at < end {
        if !starts_with(html[at..], "<a ") { at++; continue; }
        let length = find(html[at..], ">"); if length < 0 { break; }
        var href: u8[>..] = []; attribute(html[at..at + length], "href", href);
        if href == (if reference { "/reference" } else { "/learn" }) { out.append(html[cursor..at + length]); out.append(" aria-current=\"true\""); cursor = at + length; }
        at += length + 1;
    }
    out.append(html[cursor..]);
}
// The sidebar is the single source of reading order and destination titles.
fn article_navigation(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    let current = if path.len > 1 && path[path.len - 1] == '/' { path[..path.len - 1] } else { path };
    let reference = current == "/reference" || starts_with(current, "/reference/");
    if !reference && !(current == "/learn" || starts_with(current, "/learn/")) { out.append(html); return; }
    let nav = element(html, "nav", "class", if reference { "docs-reference-links" } else { "docs-learn-links" });
    let article = element(html, "article", "class", "docs-content");
    if nav < 0 || article < 0 { out.append(html); return; }
    let nav_end = find(html[nav..], "</nav>"); let article_end = find(html[article..], "</article>");
    if nav_end < 0 || article_end < 0 { out.append(html); return; }
    var arena: u8[>..] = []; var paths: Text[>..] = []; var labels: Text[>..] = [];
    var i = nav; var selected: i64 = -1;
    while i < nav + nav_end {
        if !starts_with(html[i..], "<a ") { i++; continue; }
        let length = find(html[i..], ">"); if length < 0 { break; }
        let close = i + length; let finish = find(html[close + 1..nav + nav_end], "</a>"); if finish < 0 { break; }
        var href: u8[>..] = []; attribute(html[i..close], "href", href);
        let in_section = if reference { href == "/reference" || starts_with(href, "/reference/") } else { href == "/learn" || starts_with(href, "/learn/") };
        if in_section && find(href, "#") < 0 && !used(arena, paths, href) {
            var label: u8[>..] = []; plain(label, html[close + 1..close + 1 + finish]);
            if href == current { selected = paths.len; }
            paths.push(store(arena, href)); labels.push(store(arena, label));
        }
        i = close + 1 + finish + 4;
    }
    if selected < 0 || paths.len < 2 { out.append(html); return; }
    let insert = article + article_end; out.append(html[..insert]);
    out.append("<nav class=\"docs-pagination\" aria-label=\"Article navigation\">");
    if selected > 0 {
        format(out, "<a class=\"docs-previous\" rel=\"prev\" href=\"", view(arena, paths[selected - 1]), "\"><span>← Previous</span><strong>", view(arena, labels[selected - 1]), "</strong></a>");
    }
    if selected + 1 < paths.len {
        format(out, "<a class=\"docs-next\" rel=\"next\" href=\"", view(arena, paths[selected + 1]), "\"><span>Next →</span><strong>", view(arena, labels[selected + 1]), "</strong></a>");
    }
    out.append("</nav>"); out.append(html[insert..]);
}
fn decorate(out: u8[>..]&, html: const u8[:], path: const u8[:]) {
    var selected:  u8[>..] = []; primary_nav(selected, html, path);
    var decorated: u8[>..] = []; decorate_body(decorated, selected, path);
    article_navigation(out, decorated, path);
}
