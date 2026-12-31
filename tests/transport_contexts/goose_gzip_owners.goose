import std;
import os;
import owner_loop from "../../packages/server/native";
import gzip_response from "../../packages/server/native/gzip_response";
import compress from "../../packages/server/third_party/goose_compress";

extern fn r_id() -> i64;
extern fn r_data(out: u8[>..]&);
struct Ready { port: i32 }

thread_fn serve(port: i32) {
    assert(owner_loop::start(owner_loop::Options { port: port, connections: 8, deadline_ms: 3000 }) == 0);
    var buffers = owner_loop::Workspace {};
    var codec = gzip_response::Workspace {};
    var stop_id: i64 = 0;
    assert(qput(Ready { port: port }));
    loop {
        let kind = owner_loop::next();
        if kind == 0 { break; }
        let id = r_id();
        if kind == 3 && id == stop_id { assert(owner_loop::stop() == 0); }
        if kind != 1 { continue; }
        buffers.event.clear(); r_data(buffers.event); buffers.response.clear();
        var status: i32 = 200; var mime: i32 = 0;
        if buffers.event == "/payload" {
            format(buffers.response, "owner=", port, "\n");
            for i in 128 { buffers.response.append("Goose owns and reuses this gzip encoder.\n"); }
        } else if buffers.event == "/noise" {
            var seed: i64 = 1;
            for i in 4096 { seed = (seed * 1103515245 + 12345) & 2147483647; buffers.response.push(((seed >> 16) & 255) as! u8); }
        } else if buffers.event == "/empty" {
            // Empty growable storage may have a null pointer in the C ABI.
        } else if buffers.event == "/binary" { mime = 5; buffers.response.append("binary"); }
        else if buffers.event == "/invalid" {
            assert(gzip_response::select_encoding(id, 200, -1, 1, 1) == -2);
            assert(!gzip_response::send_encoded(id, 200, 0, 0, 2, "three"));
            assert(!gzip_response::send_encoded(id, 200, 0, 2, 3, "bad"));
            assert(!gzip_response::send_encoded(id, 200, 0, 0, 262145, "bad"));
            buffers.response.append("guards passed");
        } else if buffers.event == "/identity-only" {
            assert(gzip_response::select_encoding(id, 200, 0, 512, 0) == -1);
            status = 406; buffers.response.append("no acceptable encoding");
        } else if buffers.event == "/error" { status = 404; buffers.response.append("missing"); }
        else if buffers.event == "/stop" { stop_id = id; buffers.response.append("stopping"); }
        else { buffers.response.append("ok"); }
        assert(gzip_response::reply(codec, id, status, mime, buffers.response));
        assert(codec.output.len == 0);
    }
    assert(owner_loop::finish() == 0);
}

fn main() {
    let argv = args(); assert(argv.len == 3);
    let left, left_ok = parse_int(argv[1]); let right, right_ok = parse_int(argv[2]);
    assert(left_ok && right_ok && left != right && left >= 5575 && left <= 5599 && right >= 5575 && right <= 5599);
    qlimit<Ready>(2);
    let a = thread_spawn(serve, left as i32); let b = thread_spawn(serve, right as i32);
    let first, got_first = qget<Ready>(5000); let second, got_second = qget<Ready>(5000);
    assert(got_first && got_second && first.port != second.port);
    assert(thread_wait(a) && thread_wait(b));
    print("PASS two Goose-owned gzip workspaces and independent shutdown");
}
