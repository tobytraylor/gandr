import std;
import syntax from "../../packages/highlight";
fn main() {
    var out: u8[>..] = [];
    let defs = "fn SiteNav() {}\nfn DocsSidebar() {}\n";
    syntax::code_links(out, "<SiteNav /><Unknown /><p>{\"<DocsSidebar />\"}</p>", syntax::GSX, defs);
    assert(find(out, "href=\"/source/components#component-SiteNav\"") >= 0);
    assert(find(out, "href=\"/source/components#component-DocsSidebar\"") < 0);
    assert(find(out, "Unknown") >= 0);
    assert(find(out, "<a class=\"source-component-link\" href=\"/source/components#component-Unknown\"") < 0);
    print(out);
    out.clear();
    let local = "fn Card() {}\n";
    syntax::code_links(out, "<Card /><Unknown />", syntax::GSX, local, "/source/page/demo");
    assert(find(out, "href=\"/source/page/demo#component-Card\"") >= 0);
    assert(find(out, "/source/page/demo#component-Unknown") < 0);
    out.clear();
    let shared = "fn Card() {}\nfn SiteNav() {}\n";
    syntax::code_links_with_fallback(out, "<Card />", syntax::GSX, local, "/source/page/demo", shared, "/source/components", "file0-");
    assert(find(out, "href=\"/source/page/demo#component-file0-Card\"") >= 0);
    out.clear();
    syntax::code_links_with_fallback(out, "<SiteNav />", syntax::GSX, local, "/source/page/demo", shared, "/source/components", "file0-");
    assert(find(out, "href=\"/source/components#component-SiteNav\"") >= 0);
    assert(find(out, "href=\"/source/components#component-Card\"") < 0);
}
