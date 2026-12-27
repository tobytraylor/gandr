// Native transport placement for the common renderer packet protocol.
// Generated component producers and application tasks stay outside this adapter.
namespace output_http;
import std;
import renderer;
import regions;
extern fn r_stream_write(id: i64, body: const u8[:]) -> i32;
fn packet(id: i64, p: region_renderer::Packet) -> i32 {
    var bytes: u8[>..] = [];
    if p.kind == region_renderer::HTML { bytes.append(p.bytes[..p.size]); }
    else if p.kind == region_renderer::BEGIN_PATCH {
        format(bytes, "<template data-gandr-patch=\"", p.target.owner, "-", p.target.slot, "-", p.target.generation, "\">");
    } else if p.kind == region_renderer::END_PATCH {
        bytes.append("</template><script>GandrStream.patch(document.currentScript)</script>");
    } else if p.kind == region_renderer::FINAL {
        format(bytes, "<script>GandrStream.finish(document.currentScript,\"", p.target.owner, "-", p.target.slot, "-", p.target.generation, "\",", p.status, ")</script>");
    } else if p.kind == region_renderer::SHELL_END {
        bytes.append("</div>");
    } else { return -1; }
    if bytes.len == 0 { return 1; }
    return r_stream_write(id, bytes);
}
