import std;
import async_tasks;
import job_model;
namespace q = async_tasks;
extern fn task_host_start(owner: i64, slot: i32, generation: i64, store: i32, operation: i32, key: i64, bytes: const u8[:]) -> bool;
extern fn task_host_cancel(owner: i64, slot: i32, generation: i64, store: i32);
extern fn task_host_cancel_scope(owner: i64);
extern fn task_host_body(out: u8[>..]&);
extern fn task_host_result(bytes: const u8[:]);
var model = job_model::empty();
var clock_now: i64 = 0;
var closed = false;
fn drain() {
    loop {
        let w, ok = q::take_work(model.scope); if !ok { break; }
        let t = w.ticket;
        if w.kind == q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if w.kind == q::CANCEL { task_host_cancel(t.owner, t.slot, t.generation, t.store); }
        else if !task_host_start(t.owner, t.slot, t.generation, t.store, w.request.operation, w.request.key, w.request.bytes[..w.request.size]) {
            q::reject(model.scope, t, q::Error { kind: q::TRANSPORT, code: 503 });
        }
    }
}
fn render() { var out: u8[>..] = []; job_model::render(out, model); task_host_result(out); }
export fn begin(mode: i32) -> bool {
    if closed || mode < 0 || mode > 4 { return false; }
    if model.scope.owner != 0 { q::dispose(model.scope); drain(); }
    model = job_model::begin(mode, clock_now); drain(); render(); return true;
}
export fn completed(owner: i64, slot: i32, generation: i64, store: i32, status: i32) -> bool {
    if closed { return false; }
    let t = q::Token { owner: owner, slot: slot, generation: generation, store: store };
    if !q::accepts(model.scope, t) { return false; }
    var body: u8[>..] = []; task_host_body(body);
    let accepted = job_model::receive(model, t, status, body); drain(); render(); return accepted;
}
export fn advance(now: i64) -> bool {
    if closed || now < clock_now { return false; } clock_now = now;
    if model.scope.active { q::advance(model.scope, now); drain(); render(); }
    return true;
}
export fn deadline() -> i64 { return q::observe(model.scope).deadline; }
export fn status() -> i32 { job_model::result(model).status }
export fn error() -> i32 { job_model::result(model).error.kind }
export fn total() -> i64 {
    let r = job_model::result(model);
    return if r.status == q::SUCCEEDED && r.first.status == q::SUCCEEDED && r.second.status == q::SUCCEEDED { r.first.value.number + r.second.value } else { 0 };
}
export fn dispose() { if !closed { closed = true; q::dispose(model.scope); drain(); } }
fn main() {}
