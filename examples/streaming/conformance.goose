// Executable proof: generated regions emit a shell and slots before all
// requests finish, then reveal an out-of-order sibling patch.
import std;
import stream_model_stream;
import async_tasks from "../../packages/runtime/tasks";
import region_server from "../../packages/runtime/output";
import region_server.regions;
import region_server.renderer;
namespace stream = stream_model_stream;
namespace q = async_tasks;

fn collect(m: stream::Stream&, now: i64, out: u8[>..]&, patches: i32&, whole_heading: bool&) {
    loop {
        let packet, ok = stream::next(m, now); if !ok { break; }
        if packet.kind == 1 {
            let bytes = packet.bytes[..packet.size];
            if bytes == "<h1>Streaming output</h1>" { whole_heading = true; }
            out.append(bytes);
        }
        if packet.kind == 2 { patches++; }
    }
}
fn main() {
    var m = stream::begin(0, 0); var work: q::Work[8] = [q::Work {}; 8]; var count: i32 = 0;
    loop { let item, ok = stream::take_work(m); if !ok { break; } work[count] = item; count++; }
    assert(count == 4);
    var shell: u8[>..] = []; var patches: i32 = 0; var whole_heading = false;
    collect(m, 0, shell, patches, whole_heading);
    assert(whole_heading);
    assert(find(shell, "data-region=") >= 0);
    // The second async signal resolves first. Its slot may patch while the
    // first signal and the coherent total are still pending.
    assert(stream::complete(m, work[2].ticket, 200, "22"));
    assert(stream::complete(m, work[3].ticket, 200, "23"));
    collect(m, 1, shell, patches, whole_heading); assert(patches > 0 && find(shell, "90") >= 0);
    assert(m.owner.status == q::PENDING && !m.view.closed);
    assert(stream::complete(m, work[0].ticket, 200, "12"));
    assert(stream::complete(m, work[1].ticket, 200, "13"));
    collect(m, 2, shell, patches, whole_heading);
    assert(m.view.closed && m.owner.status == q::SUCCEEDED && find(shell, "140") >= 0);
    assert(m.runtime.items == 0);
    stream::dispose(m);
    print("PASS generated output stream shell, out-of-order slot patch, and disposal");
}
