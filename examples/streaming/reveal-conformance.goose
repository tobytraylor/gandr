import std;
import reveal_stream_stream;
import async_tasks from "../../../packages/runtime/tasks";
import region_server from "../../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace stream = reveal_stream_stream; namespace q = async_tasks;
const EXPECT_FAST: bool = false;
fn collect(m: stream::Stream&, now: i64, out: u8[>..]&) { loop { let p, ok = stream::next(m, now); if !ok { break; } if p.kind == 1 { out.append(p.bytes[..p.size]); } } }
fn main() {
    var m = stream::begin(0, 0); var work: q::Work[8] = [q::Work {}; 8]; var count: i32 = 0;
    loop { let item, ok = stream::take_work(m); if !ok { break; } work[count] = item; count++; }
    assert(count == 4); var out: u8[>..] = []; collect(m, 0, out);
    assert(find(out, "Waiting one") >= 0 && find(out, "Waiting two") >= 0);
    // The second result arrives first; only natural order may reveal it.
    assert(stream::complete(m, work[2].ticket, 200, "8")); assert(stream::complete(m, work[3].ticket, 200, "10")); collect(m, 1, out);
    assert((find(out, "36") >= 0) == EXPECT_FAST);
    assert(stream::complete(m, work[0].ticket, 200, "6")); assert(stream::complete(m, work[1].ticket, 200, "8")); collect(m, 2, out);
    assert(find(out, "28") >= 0 && find(out, "36") >= 0);
    assert(find(out, "36") >= 0 && m.owner.status == q::SUCCEEDED && m.view.closed && m.runtime.items == 0);
    print("PASS generated Reveal stream");
}
