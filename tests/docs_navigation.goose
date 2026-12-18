import std;
import docs_navigation from "../website/host";
fn main() {
    let prefix = "<main class=\"container docs-layout\"><aside data-gs-node=\"7\" class=\"docs-sidebar\"><a class=\"docs-tab\" href=\"/learn\">Learn</a><a class=\"docs-tab\" href=\"/reference\">Reference</a><a href=\"/reference/signal\">signal</a></aside><article data-gs-node=\"8\" class=\"docs-content\">";
    let suffix = "</article><aside class=\"docs-toc\"><nav data-gs-node=\"9\" id=\"docs-outline\"></nav></aside></main>";
    var html: u8[>..] = []; format(html, prefix, "<h1 id=\"title\">Title</h1><h2>Hello <code>world</code></h2><h2>Hello world</h2><h3><a href=\"/learn\">Linked</a> &amp; safe</h3><h2></h2><pre>&lt;h2&gt;not a heading&lt;/h2&gt;</pre>", suffix);
    var out:  u8[>..] = []; docs_navigation::decorate(out, html, "/reference/signal");
    assert(find(out, "<h1 id=\"title\">") >= 0 && find(out, "href=\"#title\"") >= 0);
    print("PASS authored heading IDs survive and provide native outline anchors");
    assert(find(out, "<h2 id=\"hello-world\">") >= 0 && find(out, "<h2 id=\"hello-world-2\">") >= 0);
    print("PASS missing heading anchors are generated with deterministic collision suffixes");
    assert(find(out, ">Linked &amp; safe</a>") >= 0 && find(out, "href=\"#not-a-heading\"") < 0 && find(out, "href=\"#section\">Section</a>") >= 0);
    print("PASS outline labels flatten inline markup, retain escaping and ignore code samples");
    assert(find(out, "docs-layout reference-docs") >= 0 && find(out, "href=\"/reference/signal\" aria-current=\"page\"") >= 0 && find(out, "href=\"/reference\" aria-current=\"true\"") >= 0);
    print("PASS reference navigation and active page are selected natively");
    out.clear(); docs_navigation::decorate(out, html, "/learn/"); assert(find(out, "docs-layout learn-docs") >= 0 && find(out, "href=\"/learn\" aria-current=\"true\"") >= 0);
    print("PASS Learn selection survives trailing-slash navigation");
    out.clear(); docs_navigation::decorate(out, "<article><h2>Ordinary</h2></article>", "/learn"); assert(out == "<article><h2>Ordinary</h2></article>");
    print("PASS unrelated pages remain untouched");
}
