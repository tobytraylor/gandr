import std;
import db_async from "../../async";
import db from "../../../../build/packages/db";
import async_tasks from "../../../../packages/runtime/tasks";
namespace q = async_tasks;
extern fn db_test_attach() -> i32;
extern fn db_test_step();
extern fn db_test_wakeups() -> i64;
extern fn db_test_finish() -> i32;
fn wait(database: db_async::Database&, task: q::Task<db_async::Result>) -> q::Outcome<db_async::Result> {
    loop {
        let result = db_async::read(database, task);
        if result.status != q::PENDING { assert(db_async::release(database, task)); return result; }
        db_test_step(); db_async::service(database, false);
    }
}
fn main() {
    assert(db_test_attach() == 1);
    var database = db_async::create(); assert(!database.closed);
    var rejected = db_async::create(); assert(rejected.closed && db_async::close_ready(rejected));
    let inserted = db_async::insert(database, "Shared loop", true);
    db_async::service(database, false);
    assert(db_async::read(database, inserted).status == q::PENDING);
    assert(db_test_wakeups() == 0);
    let row = wait(database, inserted); assert(row.status == q::SUCCEEDED);
    let selected = wait(database, db_async::find(database, row.value.id));
    assert(selected.status == q::SUCCEEDED && selected.value.status == db_async::Status.Found);
    assert(selected.value.name[..selected.value.name_len] == "Shared loop");
    let cancelled = db_async::find(database, row.value.id);
    assert(db_async::cancel(database, cancelled));
    assert(db_async::read(database, cancelled).status == q::CANCELLED);
    assert(db_async::release(database, cancelled));
    while db_async::db_async_busy() != 0 { db_test_step(); db_async::service(database, false); }
    assert(db_test_wakeups() >= 3 && db_async::db_async_off_owner() >= 2);
    db_async::close(database); assert(db_test_finish() == 1);
    print("PASS shared reactor loop owns SQLite completion, cancellation and shutdown");
}
