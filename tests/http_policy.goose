// B366: exact protected-request policy, independently of sockets or framing.
import std;
import http_policy from "../packages/server/native";

fn expect(head: const u8[:], kind: i64, post: bool, status: i32) {
    let metadata: i64 = (5586 << 4) | kind | (if post { 4 } else { 0 });
    assert(http_policy::check(head, metadata) == status);
}
fn main() {
    let rpc = "POST /_gsx/rpc/test HTTP/1.1\r\nHost: localhost:5586\r\nX-GSX-RPC: 1\r\nContent-Type: application/octet-stream\r\n";
    expect(str(rpc, "\r\n"), 1, true, 0);
    expect(str(rpc, "Origin: http://localhost:5586\r\nSec-Fetch-Site: same-origin\r\n\r\n"), 1, true, 0);
    expect(str(rpc, "Origin: https://elsewhere.test\r\n\r\n"), 1, true, 403);
    expect(str(rpc, "Host: localhost:5586\r\n\r\n"), 1, true, 403);
    expect(str(rpc, "X-GSX-RPC: 1\r\n\r\n"), 1, true, 403);
    expect(str(rpc, "Content-Type: application/octet-stream\r\n\r\n"), 1, true, 415);
    expect(str(rpc, "Sec-Fetch-Site: cross-site\r\n\r\n"), 1, true, 403);
    let auth = "POST /_gandr/auth/test HTTP/1.1\r\nHost: 127.0.0.1:5586\r\nContent-Type: application/octet-stream\r\nX-Gandr-Auth: 1\r\n";
    expect(str(auth, "\r\n"), 2, true, 403);
    let accepted = str(auth, "Origin: http://127.0.0.1:5586\r\n");
    expect(str(accepted, "\r\n"), 2, true, 0);
    expect(str(accepted, "Cookie: a=b\r\nCookie: c=d\r\n\r\n"), 2, true, 400);
    expect("GET /auth-app HTTP/1.1\r\nHost: localhost:5586\r\nSec-Fetch-Site: cross-site\r\n\r\n", 2, false, 0);
    expect("POST /_gsx/rpc/test HTTP/1.1\r\nhost: localhost:5586\r\nx-gsx-rpc: 1\r\ncontent-type: APPLICATION/OCTET-STREAM\r\n\r\n", 1, true, 0);
    print("PASS Goose HTTP marker/origin/content-type/duplicate-header policy");
}
