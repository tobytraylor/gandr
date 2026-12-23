// Small owned-frame substrate for compiler-generated scalar async functions.
namespace async_frames;
import std;
import async_tasks;
import async_values;
namespace q = async_tasks;
const FRAMES: i64 = 16; const VALUES: i64 = 64;
struct Frame {
    active:  bool         = false, function: i32 = -1, pc: i32 = 0, argument_base: i64 = 0,
    result:  q::Task<i64> = q::Task<i64> {}, returning: bool = false, returned: i64 = 0,
    values:  i64[64]      = [0; 64], ready: bool[64] = [false; 64], enabled: bool[64] = [false; 64],
    started: bool[64]     = [false; 64], waiting: bool[64] = [false; 64], tasks: q::Task<i64>[64] = [q::Task<i64> {}; 64],
}
struct Program {
    payloads: async_values::Store = async_values::Store {},
    // Native request identity, supplied by the generated RPC boundary.  It is
    // deliberately absent from browser payloads and copied with the program
    // across every async suspension.
    context:           i64                            = 0,
    argument_capacity: i64                            = 4, scope: q::Scope, pool: q::Store<i64>, arguments: i64[64] = [0; 64], frames: Frame[16], root: q::Task<i64>,
    outcome:           q::Outcome<i64>, changed: bool = false,
}
fn text<P>(m: P&, bytes: const u8[:]) -> i64 {
    let handle = async_values::put_text(m.payloads, bytes);
    if handle == 0 { stop(m, q::FAILED, q::Error { kind: q::CAPACITY }); } return handle;
}
fn record<P>(m: P&, typ: i32, cells: const i64[:]) -> i64 {
    let handle = async_values::object(m.payloads, typ, cells);
    if handle == 0 { stop(m, q::FAILED, q::Error { kind: q::CAPACITY }); } return handle;
}
// Keep frame construction cheap.  A struct literal containing six 64-cell
// arrays is copied once for every slot when written as `[frame; 16]`, and
// again whenever a slot is reused.  The arrays already have zero/default
// values, so initialize the fixed storage in place instead of copying a
// fully populated temporary frame.
fn empty_frame() -> Frame { Frame {} }
fn reset_frame<F>(frame: F&, function: i32, argument: i64, result: q::Task<i64>) {
    frame.active = true; frame.function = function; frame.pc = 0;
    frame.argument_base = 0;
    frame.result = result; frame.returning = false; frame.returned = 0;
    for i in frame.values.len {
        frame.values[i] = 0; frame.ready[i] = false; frame.enabled[i] = false;
        frame.started[i] = false; frame.waiting[i] = false;
        frame.tasks[i] = q::Task<i64> {};
    }
}
fn empty() -> Program {
    let pool = q::Store<i64> { owner: 0, id: 0, seed: 0, cells: [q::Cell<i64> { value: 0 }; 32] };
    Program { argument_capacity: 4, scope: q::Scope {}, pool: pool, arguments: [0; 64], frames: [Frame {}; 16], root: q::Task<i64> {}, outcome: q::Outcome<i64> { status: q::PENDING, value: 0 } }
}
fn running<P>(m: const P&) -> bool { m.outcome.status == q::PENDING && m.scope.active }
fn stop<P>(m: P&, status: i32, error: q::Error = q::Error {}) {
    if m.outcome.status != q::PENDING { return; }
    m.outcome = q::Outcome<i64> { status: status, error: error, value: 0 };
    for i in m.frames.len { m.frames[i].active = false; }
    q::dispose(m.scope); m.changed = true;
}
fn spawn<P>(m: P&, function: i32, argument: i64, timeout_ms: i64 = -1) -> q::Task<i64> {
    for i in m.frames.len {
        if m.frames[i].active { continue; }
        let task = q::deferred(m.scope, m.pool, timeout_ms);
        if task.admission.kind != 0 { stop(m, q::FAILED, task.admission); return task; }
        reset_frame(m.frames[i], function, argument, task);
        // Preserve the legacy single-argument substrate contract.  The
        // generalized entrypoint below replaces this cell range when it has
        // more than one argument, while direct spawn() callers still observe
        // their argument through the normal argument bank.
        let base = i * m.argument_capacity; m.frames[i].argument_base = base; m.arguments[base] = argument;
        m.changed = true; return task;
    }
    let error = q::Error { kind: q::CAPACITY }; stop(m, q::FAILED, error); return q::Task<i64> { admission: error };
}
fn spawn_arguments<P>(m: P&, function: i32, arguments: const i64[:], timeout_ms: i64 = -1) -> q::Task<i64> {
    if arguments.len > m.argument_capacity { let error = q::Error { kind: q::INVALID }; stop(m, q::FAILED, error); return q::Task<i64> { admission: error }; }
    let task = spawn(m, function, if arguments.len > 0 { arguments[0] } else { 0 }, timeout_ms);
    if !running(m) { return task; }
    for i in m.frames.len {
        if m.frames[i].active && q::same(m.frames[i].result.ticket, task.ticket) {
            let base = i * m.argument_capacity; m.frames[i].argument_base = base;
            for j in arguments.len { m.arguments[base + j] = arguments[j]; }
            return task;
        }
    }
    let error = q::Error { kind: q::INVALID }; stop(m, q::FAILED, error); return q::Task<i64> { admission: error };
}
fn value<P>(m: P&, slot: i64, node: i64) -> bool {
    let result = q::read(m.scope, m.pool, m.frames[slot].tasks[node]);
    if result.status == q::PENDING { return false; }
    if result.status != q::SUCCEEDED { stop(m, result.status, result.error); return false; }
    m.frames[slot].values[node] = result.value; m.frames[slot].ready[node] = true; m.frames[slot].waiting[node] = false;
    q::release(m.scope, m.pool, m.frames[slot].tasks[node]); m.changed = true; return true;
}
fn finish<P>(m: P&, slot: i64) {
    if !running(m) || !m.frames[slot].active || !m.frames[slot].returning { return; }
    for i in m.frames[slot].enabled.len { if m.frames[slot].enabled[i] && !m.frames[slot].ready[i] { return; } }
    q::resolve(m.scope, m.pool, m.frames[slot].result.ticket, m.frames[slot].returned);
    m.frames[slot].active = false; m.changed = true;
}
fn settle<P>(m: P&) {
    if !running(m) { return; }
    let result = q::read(m.scope, m.pool, m.root);
    if result.status == q::PENDING { return; }
    if result.status != q::SUCCEEDED { stop(m, result.status, result.error); return; }
    m.outcome = result; for i in m.frames.len { m.frames[i].active = false; } q::dispose(m.scope); m.changed = true;
}
