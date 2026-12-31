import std;
import os;
import owner_loop from "../../packages/server/native";

extern fn r_id() -> i64;
extern fn r_data(out: u8[>..]&);
extern fn r_stats(out: u8[>..]&);
extern fn r_timer(id: i64, token: i32, delay_ms: i64) -> bool;
extern fn r_request_alive(id: i64) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;

fn main() {
    let argv = args(); assert(argv.len == 2);
    let port, valid = parse_int(argv[1]); assert(valid && port >= 5575 && port <= 5599);
    assert(owner_loop::start(owner_loop::Options { port: port as i32, connections: 8, deadline_ms: 1000 }) == 0);
    var workspace = owner_loop::Workspace {};
    var first: i64 = 0; var retired = false;
    loop {
        let event = owner_loop::next(); if event == 0 { break; }
        let id = r_id();
        if event == 3 && id == first { retired = true; }
        // The first response cancels its timer; it must not reach a new epoch.
        assert(event != 4);
        if event != 1 { continue; }
        workspace.event.clear(); r_data(workspace.event); workspace.response.clear();
        var mime: i32 = 0;
        if workspace.event == "/first" { first = id; assert(r_timer(id, 17, 1000)); }
        if workspace.event == "/second" {
            assert(first > 0 && first != id && retired && !r_request_alive(first));
            assert(!r_timer(first, 17, 1));
            assert(!r_reply_type(first, 200, 0, "stale response"));
        }
        if workspace.event == "/stats" { r_stats(workspace.response); mime = 6; }
        else { format(workspace.response, id); }
        assert(r_reply_type(id, 200, mime, workspace.response));
    }
    assert(owner_loop::finish() == 0);
}
