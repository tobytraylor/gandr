namespace db_async;
import std;
import os;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;
enum Status { Inserted, Found, Updated, Deleted, Missing, Failed, Cancelled }
struct Result { status: Status = Status.Failed, id: i64 = 0, name: u8[128] = [0; 128], name_len: i64 = 0, active: bool = false }
struct Job { native: i64 = 0, task: q::Task<Result> = q::Task<Result> {}, operation: i32 = 0 }
struct Database { scope: q::Scope, results: q::Store<Result>, jobs: Job[2] = [Job {}; 2], closed: bool = false, native_owned: bool = false }
extern fn db_async_ready() -> i32;
extern fn db_async_claim() -> i32;
extern fn db_async_start(operation: i32, schema: const u8[:], insert_sql: const u8[:], select_sql: const u8[:], update_sql: const u8[:], delete_sql: const u8[:], name: const u8[:], row_id: i64, active: bool) -> i64;
extern fn db_async_tick(wait: i32);
extern fn db_async_external() -> i32;
extern fn db_async_cancel(id: i64);
extern fn db_async_take(id: i64, state: i32&, out_id: i64&, name: u8[128]&, name_len: i64&, active: bool&) -> i32;
extern fn db_async_busy() -> i64; extern fn db_async_peak() -> i64; extern fn db_async_off_owner() -> i64; extern fn db_async_close();
fn now() -> i64 { return clock_ns() / 1000000; }
fn create() -> Database { let scope = q::scope(); assert(q::advance(scope, now())); if db_async_claim() == 0 { return Database { scope: scope, results: q::store(scope, Result {}), closed: true }; } return Database { scope: scope, results: q::store(scope, Result {}), native_owned: true }; }
fn drain_commands(d: Database&) {
    loop { let work, ok = q::take_work(d.scope); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE { for job in d.jobs { if job.native != 0 { db_async_cancel(job.native); } } }
        else if work.kind == q::CANCEL { for job in d.jobs { if job.native != 0 && q::same(job.task.ticket, work.ticket) { db_async_cancel(job.native); } } }
    }
}
fn begin(d: Database&, operation: i32, name: const u8[:], id: i64, active: bool) -> q::Task<Result> {
    if d.closed { return q::Task<Result> { admission: q::Error { kind: q::DISPOSED } }; }
    assert(q::advance(d.scope, now())); drain_commands(d);
    var slot: i64 = -1; for job, i in d.jobs { if job.native == 0 && slot < 0 { slot = i; } }
    if slot < 0 { return q::Task<Result> { admission: q::Error { kind: q::CAPACITY } }; }
    let task = q::start(d.scope, d.results, q::request(operation, ""), 10000); if task.admission.kind != 0 { return task; }
    let work, ok = q::take_work(d.scope); assert(ok && work.kind == q::START && q::same(work.ticket, task.ticket));
    let native = db_async_start(operation, db::SCHEMA, db::INSERT_SQL, db::SELECT_SQL, db::UPDATE_SQL, db::DELETE_SQL, name, id, active);
    if native == 0 { q::reject(d.scope, task.ticket, q::Error { kind: q::CAPACITY }); return task; }
    d.jobs[slot] = Job { native: native, task: task, operation: operation }; return task;
}
fn service(d: Database&, wait: bool) {
    if d.scope.active { assert(q::advance(d.scope, now())); }
    drain_commands(d);
    for job, i in d.jobs { if job.native != 0 {
        if !q::accepts(d.scope, job.task.ticket) { db_async_cancel(job.native); }
        db_async_tick(if wait { 1 } else { 0 });
        if d.scope.active { assert(q::advance(d.scope, now())); }
        var state: i32 = 0; var id: i64 = 0; var name: u8[128] = [0; 128]; var length: i64 = 0; var active = false;
        let status = db_async_take(job.native, state, id, name, length, active);
        if status != 1 { continue; }
        if q::accepts(d.scope, job.task.ticket) {
            if state == 1 { assert(q::resolve(d.scope, d.results, job.task.ticket, Result { status: if job.operation == 1 { Status.Inserted } else if job.operation == 3 { Status.Updated } else if job.operation == 4 { Status.Deleted } else { Status.Found }, id: id, name: name, name_len: length, active: active })); }
            else if state == 3 { q::reject(d.scope, job.task.ticket, q::Error { kind: q::CANCELLATION }); }
            else if state == 4 { assert(q::resolve(d.scope, d.results, job.task.ticket, Result { status: Status.Missing })); }
            else { assert(q::resolve(d.scope, d.results, job.task.ticket, Result { status: Status.Failed })); }
        }
        d.jobs[i] = Job {};
    } }
}
fn insert(d: Database&, name: const u8[:], active: bool) -> q::Task<Result> { return begin(d, 1, name, 0, active); }
fn find(d: Database&, id: i64) -> q::Task<Result> { return begin(d, 2, "", id, false); }
fn update(d: Database&, id: i64, name: const u8[:], active: bool) -> q::Task<Result> { return begin(d, 3, name, id, active); }
fn delete(d: Database&, id: i64) -> q::Task<Result> { return begin(d, 4, "", id, false); }
fn read(d: const Database&, task: q::Task<Result>) -> q::Outcome<Result> { return q::read(d.scope, d.results, task); }
fn finish(d: Database&, task: q::Task<Result>) -> q::Outcome<Result> { loop { service(d, true); let out = read(d, task); if out.status != q::PENDING { if task.admission.kind == 0 { q::release(d.scope, d.results, task); } return out; } } }
fn release(d: Database&, task: q::Task<Result>) -> bool { return q::release(d.scope, d.results, task); }
fn cancel(d: Database&, task: q::Task<Result>) -> bool { let ok = q::cancel(d.scope, task); service(d, false); return ok; }
fn close_ready(d: Database&) -> bool {
    if !d.native_owned { return true; }
    if !d.closed { d.closed = true; q::dispose(d.scope); }
    service(d, false);
    if db_async_busy() != 0 { return false; }
    db_async_close(); d.native_owned = false; return true;
}
fn close(d: Database&) {
    if d.closed { return; }
    if db_async_external() != 0 { assert(close_ready(d)); return; }
    d.closed = true; q::dispose(d.scope);
    loop { service(d, true); if db_async_busy() == 0 { break; } }
    db_async_close(); d.native_owned = false;
}
