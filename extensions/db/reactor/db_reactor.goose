// Bounded owner-side mapping from request identities to typed SQLite tasks.
// The external event loop, not this module, pumps libuv.
namespace db_reactor;
import std;
import db_async from "../async";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;
struct Pending { owner: i64 = 0, tag: i32 = 0, task: q::Task<db_async::Result> = q::Task<db_async::Result> {} }
struct Host { database: db_async::Database, pending: Pending[2] = [Pending {}; 2] }
struct Completion { owner: i64 = 0, tag: i32 = 0, result: q::Outcome<db_async::Result> }
fn create() -> Host { return Host { database: db_async::create() }; }
fn start_find(host: Host&, owner: i64, tag: i32, key: i64) -> bool {
    if owner <= 0 || tag <= 0 || host.database.closed { return false; }
    var slot: i64 = -1;
    for entry, i in host.pending { if entry.owner == owner && entry.tag == tag { return false; } if entry.owner == 0 && slot < 0 { slot = i; } }
    if slot < 0 { return false; }
    let task = db_async::find(host.database, key); if task.admission.kind != 0 { return false; }
    host.pending[slot] = Pending { owner: owner, tag: tag, task: task }; return true;
}
fn service(host: Host&) { db_async::service(host.database, false); }
fn take(host: const Host&) -> Completion, bool {
    for entry in host.pending { if entry.owner == 0 { continue; } let result = db_async::read(host.database, entry.task); if result.status != q::PENDING { return Completion { owner: entry.owner, tag: entry.tag, result: result }, true; } }
    return Completion { result: q::Outcome<db_async::Result> { status: q::PENDING, value: db_async::Result {} } }, false;
}
fn acknowledge(host: Host&, owner: i64, tag: i32) -> bool {
    for entry, i in host.pending { if entry.owner == owner && entry.tag == tag && owner > 0 {
        if db_async::read(host.database, entry.task).status == q::PENDING { return false; }
        let released = db_async::release(host.database, entry.task); host.pending[i] = Pending {}; return released;
    } } return false;
}
fn cancel(host: Host&, owner: i64, tag: i32) -> bool {
    var cancelled = false;
    for entry, i in host.pending { if entry.owner == owner && (tag < 0 || entry.tag == tag) && owner > 0 {
        db_async::cancel(host.database, entry.task); db_async::release(host.database, entry.task); host.pending[i] = Pending {}; cancelled = true;
        if tag >= 0 { return true; }
    } } return cancelled;
}
fn close_ready(host: Host&) -> bool {
    for entry in host.pending { if entry.owner != 0 { cancel(host, entry.owner, entry.tag); } }
    return db_async::close_ready(host.database);
}
