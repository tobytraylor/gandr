import http_policy from "../../packages/server/native";
// Transport-only fixture: real timers keep producing after headers are sent.
import std;
import os;
extern fn r_start(port: i32, capacity: i32, deadline: i64, workers: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_timer(id: i64, token: i32, delay: i64) -> bool;
extern fn r_stream_begin(id: i64, status: i32, mime: i32) -> i32;
extern fn r_stream_write(id: i64, body: const u8[:]) -> i32;
extern fn r_stream_end(id: i64) -> i32;
extern fn r_stream_abort(id: i64) -> bool;
extern fn r_reply(id: i64, status: i32, body: const u8[:]) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
extern fn r_stats(out: u8[>..]&);
extern fn r_finish() -> i32;
struct Frame { id: i64 = 0, phase: i32 = 0, ready: bool = false, bulk: bool = false }
var frames: Frame[64];
var bulk:   u8[16384] = [120; 16384];
fn pump(f: Frame&) {
    if f.phase == 0 {
        let wrote = r_stream_write(f.id, "<main>Shell is ready</main>");
        if wrote < 0 { r_stream_abort(f.id); return; }
        if wrote == 0 { return; }
        f.phase = 1;
        assert(r_timer(f.id, 1, if f.bulk { 1 } else { 250 }));
        return;
    }
    if !f.ready { return; }
    if f.phase == 1 {
        let wrote = r_stream_write(f.id, if f.bulk { bulk } else { "<p>Late result</p>" });
        if wrote < 0 { r_stream_abort(f.id); return; }
        if wrote == 0 { return; }
        f.phase = if f.bulk { 1 } else { 2 };
        if f.bulk { return; }
    }
    if f.phase == 2 {
        let ended = r_stream_end(f.id);
        if ended < 0 { r_stream_abort(f.id); }
        if ended > 0 { f.phase = 3; }
    }
}
fn main() {
    let argv = args(); assert(argv.len == 2);
    let port, ok = parse_int(argv[1]); assert(ok && port >= 5575 && port <= 5599);
    assert(r_start(port as i32, 64, 1500, 2) == 0);
    var document: u8[>..] = []; for i in 128 { document.append("<p>Résumé — repeated content for compression.</p>\n"); }
    var data:     u8[>..] = [];
    loop {
        let kind = http_policy::next(); if kind == 0 { break; }
        let id = r_id(); let slot = id % 64; data.clear(); r_data(data);
        if kind == 1 {
            if data == "/stats" { var stats: u8[>..] = []; r_stats(stats); r_reply(id, 200, stats); continue; }
            if data == "/plain" { assert(r_reply(id, 200, "ordinary reply")); continue; }
            if data == "/compressed" { assert(r_reply_type(id, 200, 1, document)); continue; }
            if data != "/stream" && data != "/bulk" { r_reply(id, 404, "missing"); continue; }
            let started = r_stream_begin(id, 200, 1);
            if started < 0 { r_reply(id, 400, "stream requires HTTP/1.1"); continue; }
            frames[slot] = Frame { id: id, bulk: data == "/bulk" };
            // Header is in flight; no second write may be admitted yet.
            assert(r_stream_write(id, "must wait") == 0);
            assert(!r_reply(id, 200, "must not replace headers"));
            continue;
        }
        if frames[slot].id != id { continue; }
        if kind == 3 { frames[slot] = Frame {}; continue; }
        if kind == 2 && r_token() == 1 { frames[slot].ready = true; }
        if kind == 2 || kind == 5 { pump(frames[slot]); }
    }
    assert(r_finish() == 0);
}
