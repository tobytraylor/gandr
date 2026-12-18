import std;
import region_server from "../../../packages/runtime/output";
import region_server.renderer;
namespace r = regions;
namespace v = region_renderer;
fn main() {
    var s = r::runtime(r::Config { regions: 2, items: 8, bytes: 1280, per_region: 4, io: 2 });
    let root = r::create(s); assert(root.slot == 0);
    let value = "line\r\nnul <&>\"'";
    assert(r::emit(s, root, r::text(value)) == r::OK); assert(r::finish(s, root));
    var view = v::renderer(s, root, 0, 10); var out: u8[>..] = [];
    loop { let p, ok = v::next(view, s, 10); if !ok { break; } if p.kind == v::HTML { out.append(p.bytes[..p.size]); } }
    assert(write_file("build/html-escape/stream.html", out)); print(out);
}
