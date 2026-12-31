// Optional complete-response codec. Import explicitly; identity-only owner
// loops need not load the compression package or reserve encoder workspace.
namespace gzip_response;
import std;
import compress from "../../third_party/goose_compress";

const IDENTITY:    i32 = 0;
const GZIP:        i32 = 1;
const BROTLI:      i32 = 2;
const DEFLATE:     i32 = 3;
const LEVEL:       i64 = 3;
const INPUT_CHUNK: i64 = 16 * 1024;

// Construct once outside the request loop. Reset the large inline encoder in
// place and reuse output capacity; no workspace pointer crosses the C boundary.
root struct Workspace {
    encoder: compress::Encoder[>..] = [],
    output:  u8[>..]                = [],
}

extern fn select_encoding(id: i64, status: i32, mime: i32, raw_len: i64, supported: i32) -> i32 = "r_response_encoding";
extern fn send_encoded(id: i64, status: i32, mime: i32, encoding: i32, raw_len: i64, body: const u8[:]) -> bool = "r_reply_encoded";
extern fn send_native(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool = "r_reply_type";

fn unavailable(id: i64) -> bool {
    return send_encoded(id, 503, 0, IDENTITY, 16, "encoder capacity");
}
fn identity_fallback(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool {
    if select_encoding(id, status, mime, body.len, 0) == IDENTITY {
        return send_encoded(id, status, mime, IDENTITY, body.len, body);
    }
    return unavailable(id);
}

// C validates metadata/negotiation, consumes writable bytes immediately and
// owns any copied unsent suffix before returning.
// This is synchronous encoding, not a streaming/yielding encoder bank.
fn reply(workspace: Workspace&, id: i64, status: i32, mime: i32, body: const u8[:], all_codecs: bool = false) -> bool {
    workspace.output.clear();
    let coding = select_encoding(id, status, mime, body.len, if all_codecs { 7 } else { GZIP });
    if coding == -2 { return false; }
    if coding == -1 { return send_encoded(id, 406, 0, IDENTITY, 22, "no acceptable encoding"); }
    if coding == IDENTITY { return send_encoded(id, status, mime, IDENTITY, body.len, body); }
    if coding == BROTLI { return send_native(id, status, mime, body); }
    if coding != GZIP && coding != DEFLATE { return false; }

    if workspace.encoder.len == 0 { workspace.encoder.push(compress::encoder()); }
    compress::reset(workspace.encoder[0], if coding == DEFLATE { compress::ZLIB } else { compress::GZIP }, LEVEL);
    let limit = body.len + body.len / 8 + 65536;
    var at: i64 = 0;
    while at < body.len {
        let end = min(body.len, at + INPUT_CHUNK);
        compress::write(workspace.encoder[0], body[at..end], workspace.output);
        at = end;
        if workspace.output.len > limit {
            workspace.output.clear();
            return identity_fallback(id, status, mime, body);
        }
    }
    compress::finish(workspace.encoder[0], workspace.output);
    if workspace.output.len > limit {
        workspace.output.clear();
        return identity_fallback(id, status, mime, body);
    }
    if workspace.output.len >= body.len && select_encoding(id, status, mime, body.len, 0) == IDENTITY {
        workspace.output.clear();
        return send_encoded(id, status, mime, IDENTITY, body.len, body);
    }
    let accepted = send_encoded(id, status, mime, coding, body.len, workspace.output);
    workspace.output.clear();
    return accepted;
}
