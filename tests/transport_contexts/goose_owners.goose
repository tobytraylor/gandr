// Actual Goose worker programs, local task graphs and caller-owned buffers.
import std;
import os;
import owner_loop from "../../packages/server/native";
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
extern fn r_stream_begin(id: i64, status: i32, mime: i32) -> i32;
extern fn r_id() -> i64;
extern fn r_token() -> i32;
extern fn r_status() -> i32;
extern fn r_data(out: u8[>..]&);
extern fn r_now() -> i64;
extern fn r_stats(out: u8[>..]&);
extern fn r_timer(id: i64, token: i32, delay: i64) -> bool;
extern fn r_work(id: i64, token: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, token: i32) -> bool;
extern fn r_reply(id: i64, status: i32, body: const u8[:]) -> bool;

extern fn brotli_owner_probe() -> i32;
struct Ready { port: i32 }
struct Frame {
    id:   i64           = 0, scope: q::Scope = q::Scope {},
    pool: q::Store<i64> = q::Store<i64> { owner: 0, id: 0, seed: 0, cells: [q::Cell<i64> { value: 0 }; 32] },
    task: q::Task<i64>  = q::Task<i64> {},
}

fn drain(f: Frame&) {
    loop {
        let command, more = q::take_work(f.scope); if !more { return; }
        if command.kind == q::CANCEL || command.kind == q::CANCEL_SCOPE { r_cancel(f.id, 1); }
        else if command.kind == q::START {
            let accepted = if command.request.operation == 1 { r_work(f.id, 1, 500) }
                else { r_timer(f.id, 1, 20) };
            if !accepted { q::reject(f.scope, command.ticket, q::Error { kind: q::CAPACITY }); }
        }
    }
}
fn dispose(f: Frame&) {
    q::dispose(f.scope); drain(f);
    assert(!q::resolve(f.scope, f.pool, f.task.ticket, -1));
    f.id = 0;
}
fn publish(f: Frame&, port: i32, workspace: owner_loop::Workspace&) -> bool {
    drain(f);
    let result = q::read(f.scope, f.pool, f.task);
    if result.status == q::PENDING { return false; }
    workspace.response.clear();
    format(workspace.response, "{\"owner\":", port, ",\"request\":", f.id, ",\"value\":", result.value, "}");
    let success = result.status == q::SUCCEEDED;
    assert(r_reply(f.id, if success { 200 } else { 503 }, workspace.response));
    q::dispose(f.scope); drain(f); return success;
}

thread_fn serve(port: i32) {
    // Invalid startup must release its implicit owner; duplicate live startup
    // must fail without replacing the running owner's connection/task state.
    assert(owner_loop::start(owner_loop::Options { port: 0 }) != 0);
    assert(owner_loop::start(owner_loop::Options { port: port, connections: 8, deadline_ms: 3000, auxiliary_limit: 1, brotli: true }) == 0);
    assert(owner_loop::start(owner_loop::Options { port: port }) != 0);
    assert(qput(Ready { port: port }));
    var workspace = owner_loop::Workspace {};
    var frames:    Frame[4] = [Frame {}; 4];
    var completed: i64      = 0;
    var stop_id:   i64      = 0;
    var stream_id: i64      = 0;
    loop {
        let kind = owner_loop::next(); if kind == 0 { break; }
        let id = r_id();
        workspace.event.clear(); r_data(workspace.event);
        if kind == 1 {
            workspace.response.clear();
            if workspace.event == "/health" { assert(r_reply(id, 200, "ok")); }
            else if workspace.event == "/brotli-stream" {
                if stream_id != 0 { assert(r_reply(id, 503, "stream capacity")); }
                else { stream_id = id; assert(r_stream_begin(id, 200, 1) == 1); }
            } else if workspace.event == "/brotli-payload" {
                for i in 64 { workspace.response.append("Brotli belongs to this owner.\n"); }
                assert(r_reply(id, 200, workspace.response));
            } else if workspace.event == "/state" {
                format(workspace.response, "{\"owner\":", port, ",\"completed\":", completed, ",\"transport\":");
                r_stats(workspace.response); workspace.response.append("}");
                assert(r_reply(id, 200, workspace.response));
            } else if workspace.event == "/stop" { stop_id = id; assert(r_reply(id, 200, "stopping")); }
            else if workspace.event == "/work" || workspace.event == "/timer" {
                var slot: i64 = -1;
                for i in frames.len { if frames[i].id == 0 { slot = i; break; } }
                if slot < 0 { assert(r_reply(id, 503, "frame capacity")); continue; }
                frames[slot].id = id; frames[slot].scope = q::scope();
                assert(q::advance(frames[slot].scope, r_now()));
                frames[slot].pool = q::store(frames[slot].scope, 0 as i64);
                frames[slot].task = q::start(frames[slot].scope, frames[slot].pool,
                    q::request(if workspace.event == "/work" { 1 } else { 2 }, ""));
                assert(frames[slot].task.admission.kind == 0);
                if publish(frames[slot], port, workspace) { completed++; }
            } else { assert(r_reply(id, 404, "missing")); }
        } else if kind == 2 {
            for i in frames.len {
                if frames[i].id != id || r_token() != 1 { continue; }
                assert(q::advance(frames[i].scope, r_now()));
                if r_status() == 200 { assert(q::resolve(frames[i].scope, frames[i].pool, frames[i].task.ticket, port as i64)); }
                else { q::reject(frames[i].scope, frames[i].task.ticket, q::Error { kind: q::TRANSPORT }); }
                if publish(frames[i], port, workspace) { completed++; }
            }
        } else if kind == 3 {
            if id == stream_id { stream_id = 0; }
            for i in frames.len { if frames[i].id == id { dispose(frames[i]); } }
            if id == stop_id { assert(owner_loop::stop() == 0); }
        }
    }
    for i in frames.len { if frames[i].id != 0 { dispose(frames[i]); } }
    assert(owner_loop::finish() == 0);
}
fn main() {
    assert(brotli_owner_probe() == 0);
    let argv = args(); assert(argv.len == 3);
    let left, left_ok = parse_int(argv[1]); let right, right_ok = parse_int(argv[2]);
    assert(left_ok && right_ok && left != right && left >= 5575 && right <= 5599 && right >= 5575 && left <= 5599);
    qlimit<Ready>(2);
    let a = thread_spawn(serve, left as i32); let b = thread_spawn(serve, right as i32);
    let first, got_first = qget<Ready>(5000); let second, got_second = qget<Ready>(5000);
    assert(got_first && got_second && first.port != second.port);
    assert(thread_wait(a) && thread_wait(b));
    print("PASS Goose-owned loops, sticky typed tasks, bounded auxiliary work and workspace lifetimes");
}
