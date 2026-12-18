// Runtime-only proof for a static Loading output region. The generated stream
// uses the same set_fallback/renderer path after compiler integration.
import std;
import region_server from "../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace r = regions; namespace v = region_renderer;
fn main() {
    var s = r::runtime(r::Config { regions: 2, items: 8, bytes: 1280, per_region: 4, io: 2 });
    let root = r::create(s); let child = r::create(s, root); assert(root.slot == 0 && child.slot == 1);
    assert(r::set_fallback(s, child, "<p>Loading…</p>"));
    assert(r::emit(s, root, r::child(child)) == r::OK);
    var view = v::renderer(s, root, 0, 10); var p, ok = v::next(view, s, 0); assert(!ok);
    p, ok = v::next(view, s, 10); assert(ok && p.kind == v::HTML);
    assert(find(p.bytes[..p.size], "Loading…") >= 0);
    r::finish(s, child); p, ok = v::next(view, s, 11); assert(!ok || p.kind != v::ERROR);
    print("PASS Loading region fallback honors one shared deadline");
}
