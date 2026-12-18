import std;
import boundary_values_stream;
import boundary_values;
import async_tasks from "__TASKS__";
import region_server from "__OUTPUT__";
import region_server.renderer;
namespace generated = boundary_values_stream;
namespace q = async_tasks;
fn collect(s: generated::Stream&, out: u8[>..]&) {
    loop { let p, ok = generated::next(s, 0); if !ok { break; } if p.kind == region_renderer::HTML { out.append(p.bytes[..p.size]); } }
}
fn main() {
    var s = generated::begin(0, 0); var work: q::Work[4] = [q::Work {}; 4]; var count: i64 = 0;
    loop { let item, ok = generated::take_work(s); if !ok { break; } assert(count < 4); work[count] = item; count++; }
    assert(count == 4); var out: u8[>..] = []; collect(s, out); assert(find(out, "Waiting for both") >= 0 && find(out, "Both values:") < 0);
    assert(generated::complete(s, work[0].ticket, 200, "6")); assert(generated::complete(s, work[1].ticket, 200, "8"));
    collect(s, out); assert(find(out, "data-gs-text") < 0 && find(out, "Both values:") < 0);
    assert(generated::complete(s, work[2].ticket, 200, "8")); assert(generated::complete(s, work[3].ticket, 200, "10"));
    collect(s, out); assert(find(out, ">28</span>") >= 0 && find(out, ">36</span>") >= 0 && find(out, "Both values:") >= 0);
    assert(s.view.closed && s.runtime.items == 0 && boundary_values::valid(s.owner.published));
    generated::dispose(s); print("PASS Loading waits for every required value before emitting its child");
}
