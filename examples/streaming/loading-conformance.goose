// Focused proof for the bounded Loading + streaming output integration.
import std;
import loading_stream_stream;
import async_tasks from "../../../packages/runtime/tasks";
import region_server from "../../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace stream = loading_stream_stream;
namespace q = async_tasks;
namespace r = regions; namespace v = region_renderer;

fn five_child_progress() {
    // A normal parent with five children must make progress even though the
    // bounded parent queue admits only four records at once.
    var s = r::runtime(r::Config { regions: 6, items: 24, bytes: 3840, per_region: 4, io: 2 });
    let root = r::create(s); var children: r::OutputHandle[5] = [r::OutputHandle {}; 5];
    for i in 5 { children[i] = r::create(s, root); assert(r::emit(s, children[i], r::text("child")) == r::OK); assert(r::finish(s, children[i])); }
    var view = v::renderer(s, root, 0, 0); var emitted: i32 = 0;
    for i in 4 { assert(r::emit(s, root, r::child(children[i])) == r::OK); }
    for turn in 32 { let p, ok = v::next(view, s, 0); if !ok { break; } if p.kind == v::HTML { emitted++; } }
    assert(r::emit(s, root, r::child(children[4])) == r::OK);
    assert(r::finish(s, root));
    for turn in 32 { let p, ok = v::next(view, s, 0); if !ok { break; } if p.kind == v::HTML { emitted++; } }
    assert(emitted >= 5 && s.items == 0);
}

fn collect(m: stream::Stream&, now: i64, out: u8[>..]&, fallbacks: i32&) {
    loop {
        let p, ok = stream::next(m, now); if !ok { break; }
        if p.kind == 1 { out.append(p.bytes[..p.size]); if find(p.bytes[..p.size], "Loading…") >= 0 { fallbacks++; } }
    }
}
fn main() {
    five_child_progress();
    var m = stream::begin(0, 10); var work: q::Work[8] = [q::Work {}; 8]; var count: i32 = 0;
    loop { let item, ok = stream::take_work(m); if !ok { break; } work[count] = item; count++; }
    assert(count == 2);
    var out: u8[>..] = []; var fallbacks: i32 = 0; collect(m, 0, out, fallbacks);
    assert(fallbacks == 0);
    collect(m, 10, out, fallbacks);
    assert(fallbacks == 1 && find(out, "Loading…") >= 0);
    assert(stream::complete(m, work[0].ticket, 200, "6"));
    assert(stream::complete(m, work[1].ticket, 200, "8"));
    collect(m, 11, out, fallbacks); collect(m, 12, out, fallbacks); assert(find(out, "28") >= 0);
    assert(m.owner.status == q::SUCCEEDED && m.view.closed && m.runtime.items == 0);
    print("PASS Loading fallback precedes late stream completion");
}
