import std;
import os;
import owner_loop from "../../packages/server/native";

extern fn r_id() -> i64;
extern fn r_data(out: u8[>..]&);
extern fn r_stats(out: u8[>..]&);
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;

fn main() {
    let argv = args(); assert(argv.len == 2);
    let port, ok = parse_int(argv[1]); assert(ok && port >= 5575 && port <= 5599);
    assert(owner_loop::start(owner_loop::Options { port: port as i32, connections: 8, deadline_ms: 10000 }) == 0);
    var workspace = owner_loop::Workspace {};
    loop {
        let event = owner_loop::next(); if event == 0 { break; }
        if event != 1 { continue; }
        let id = r_id(); workspace.event.clear(); r_data(workspace.event); workspace.response.clear();
        if workspace.event == "/large" {
            for i in 65536 { workspace.response.append("0123456789abcdef"); }
            assert(r_reply_type(id, 200, 1, workspace.response));
            // A queued suffix must own a copy before the FFI borrow ends.
            for i in 0..workspace.response.len { workspace.response[i] = 'Z'; }
        } else if workspace.event == "/stop" {
            assert(r_reply_type(id, 200, 0, "stopping"));
            // Also exercise cancellation with a full-send completion queued.
            assert(owner_loop::stop() == 0);
        } else {
            let stats = workspace.event == "/stats";
            if stats { r_stats(workspace.response); } else { workspace.response.append("small response"); }
            assert(r_reply_type(id, 200, if stats { 6 } else { 0 }, workspace.response));
        }
    }
    assert(owner_loop::finish() == 0);
}
