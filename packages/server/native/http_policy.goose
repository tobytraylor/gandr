// HTTP application policy runs after the native pump returns to Goose.
// C owns framing/sockets; no C callback reenters the active Goose program.
// Approval may still wait for a body; an application receives only a full request.
namespace http_policy;
import std;

extern fn next_io() -> i32 = "r_next";
extern fn current_id() -> i64 = "r_id";
extern fn request_head(id: i64, out: u8[>..]&) -> i64 = "r_http_policy_head";
extern fn accept(id: i64) -> bool = "r_http_policy_accept";
extern fn reject(id: i64, status: i32, message: const u8[:]) -> bool = "r_http_policy_reject";

const POLICY_REQUEST: i32 = 6;
const RPC:            i64 = 1;
const AUTH:           i64 = 2;

struct Field { count: i32 = 0, first: i64 = 0, last: i64 = 0 }
fn lower(b: u8) -> u8 { if b >= 'A' && b <= 'Z' { return b + 32; } return b; }
fn equal_ci(a: const u8[:], b: const u8[:]) -> bool {
    if a.len != b.len { return false; }
    for i in a.len { if lower(a[i]) != lower(b[i]) { return false; } }
    return true;
}
// Header syntax/framing is checked by C before this bounded owned copy arrives.
// Keep spans into that copy, rather than allocate each field's text.
fn field(head: const u8[:], name: const u8[:], cr: const ByteSet&) -> Field {
    let first = find_any(head, cr);
    if first < 0 || first + 1 >= head.len || head[first + 1] != '\n' { return Field { count: -1 }; }
    var at = first + 2;
    var result = Field {};
    while at < head.len - 2 {
        let offset = find_any(head[at..], cr);
        if offset < 0 { return Field { count: -1 }; }
        let end = at + offset;
        if end + 1 >= head.len || head[end + 1] != '\n' { return Field { count: -1 }; }
        let colon = find(head[at..end], ":");
        if colon <= 0 { return Field { count: -1 }; }
        if equal_ci(head[at..at + colon], name) {
            result.count += 1;
            if result.count > 1 { return result; }
            var begin = at + colon + 1;
            var last = end;
            while begin < last && (head[begin] == ' ' || head[begin] == '\t') { begin += 1; }
            while last > begin && (head[last - 1] == ' ' || head[last - 1] == '\t') { last -= 1; }
            result.first = begin; result.last = last;
        }
        at = end + 2;
    }
    return result;
}

// Metadata: local port in bits4+, kind in bits0..1, POST in bit2.
// Return the established HTTP status, or0 to admit the request.
fn check(head: const u8[:], metadata: i64) -> i32 {
    let kind = metadata & 3;
    let post = (metadata & 4) != 0;
    let port = metadata >> 4;
    if head.len == 0 || head.len > 8192 || port < 1 || port > 65535 || (kind != RPC && kind != AUTH) { return 400; }
    let cr = byte_set("\r");
    if kind == RPC {
        let marker = field(head, "X-GSX-RPC", cr);
        if marker.count != 1 || head[marker.first..marker.last] != "1" { return 403; }
    }
    if kind == RPC || post {
        let content = field(head, "Content-Type", cr);
        if content.count != 1 || !equal_ci(head[content.first..content.last], "application/octet-stream") { return 415; }
    }
    let host = field(head, "Host", cr);
    if host.count != 1 { return 403; }
    let host_value = head[host.first..host.last];
    let numeric = str("127.0.0.1:", port);
    let named = str("localhost:", port);
    if host_value != numeric && host_value != named { return 403; }
    if kind == AUTH && post {
        let marker = field(head, "X-Gandr-Auth", cr);
        if marker.count != 1 || head[marker.first..marker.last] != "1" { return 403; }
    }
    let origin = field(head, "Origin", cr);
    if origin.count < 0 || origin.count > 1 { return 403; }
    if origin.count == 1 {
        let expected = str("http://", host_value);
        if head[origin.first..origin.last] != expected { return 403; }
    } else if kind == AUTH && post { return 403; }
    let site = field(head, "Sec-Fetch-Site", cr);
    if site.count < 0 || site.count > 1 { return 403; }
    if (kind == RPC || post) && site.count == 1 && head[site.first..site.last] != "same-origin" { return 403; }
    if kind == AUTH {
        let cookie = field(head, "Cookie", cr);
        if cookie.count < 0 || cookie.count > 1 { return 400; }
    }
    return 0;
}

fn next() -> i32 {
    var head: u8[>..] = [];
    loop {
        let kind = next_io();
        if kind != POLICY_REQUEST { return kind; }
        let id = current_id();
        head.clear();
        let metadata = request_head(id, head);
        // The peer may have closed before its queued policy event was consumed.
        if metadata == 0 { continue; }
        let status = check(head, metadata);
        if status == 0 {
            if accept(id) { return 1; }
        } else {
            let message = if (metadata & 3) == RPC { "invalid RPC headers" }
                else if status == 415 { "auth content type required" }
                else { "invalid auth origin" };
            reject(id, status, message);
        }
    }
}
