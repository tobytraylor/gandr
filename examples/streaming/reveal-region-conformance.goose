import std;
import region_server from "../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace r = regions; namespace v = region_renderer;
fn main() {
    var s = r::runtime(r::Config { regions: 3, items: 12, bytes: 1920, per_region: 4, io: 2 });
    let root = r::create(s); let first = r::create(s, root); let second = r::create(s, root);
    assert(r::set_fallback(s, first, "<p>One</p>")); assert(r::set_fallback(s, second, "<p>Two</p>"));
    assert(r::set_reveal(s, first, 0, 1, 0, 2)); assert(r::set_reveal(s, second, 0, 1, 1, 2));
    assert(r::emit(s, root, r::child(first)) == r::OK); assert(r::emit(s, root, r::child(second)) == r::OK);
    var view = v::renderer(s, root, 0, 0); var seen_one = false; var seen_two = false;
    for turn in 12 { let p, ok = v::next(view, s, 0); if !ok { break; } if find(p.bytes[..p.size], "One") >= 0 { seen_one = true; } if find(p.bytes[..p.size], "Two") >= 0 { seen_two = true; } }
    assert(seen_one && !seen_two);
    r::finish(s, first);
    for turn in 12 { let p, ok = v::next(view, s, 1); if !ok { break; } if find(p.bytes[..p.size], "Two") >= 0 { seen_two = true; } }
    assert(seen_two);
    print("PASS sequential Reveal region gating");
}
