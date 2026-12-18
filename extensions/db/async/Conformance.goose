import std;
import db_async;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;
fn main() {
    assert(db_async::db_async_ready() == 1); var database = db_async::create();
    let foreign = db_async::create(); assert(foreign.closed); db_async::close(foreign);
    let inserted = db_async::insert(database, "Ada", true); let pending = db_async::read(database, inserted); assert(pending.status == q::PENDING);
    let first = db_async::finish(database, inserted); assert(first.status == q::SUCCEEDED && first.value.status == db_async::Status.Inserted);
    let selected = db_async::finish(database, db_async::find(database, first.value.id)); assert(selected.status == q::SUCCEEDED && selected.value.status == db_async::Status.Found && selected.value.name_len == 3);
    let updated = db_async::finish(database, db_async::update(database, first.value.id, "Updat", false)); assert(updated.status == q::SUCCEEDED && updated.value.status == db_async::Status.Updated);
    let deleted = db_async::finish(database, db_async::delete(database, first.value.id)); assert(deleted.status == q::SUCCEEDED && deleted.value.status == db_async::Status.Deleted);
    let deleted_again = db_async::finish(database, db_async::delete(database, first.value.id)); assert(deleted_again.status == q::SUCCEEDED && deleted_again.value.status == db_async::Status.Missing);
    let cancelled = db_async::find(database, 999); assert(db_async::cancel(database, cancelled)); let stopped = db_async::finish(database, cancelled); assert(stopped.status == q::CANCELLED);
    let a = db_async::insert(database, "One", true); let b = db_async::insert(database, "Two", false); let c = db_async::insert(database, "Three", true); assert(c.admission.kind == q::CAPACITY); let aa = db_async::finish(database, a); let bb = db_async::finish(database, b); assert(aa.status == q::SUCCEEDED && bb.status == q::SUCCEEDED);
    for i in 70 {
        let reused = db_async::finish(database, db_async::find(database, 999));
        assert(reused.status == q::SUCCEEDED && reused.value.status == db_async::Status.Missing);
    }
    assert(db_async::db_async_peak() == 2 && db_async::db_async_off_owner() >= 2);
    db_async::close(database);
    let reopened = db_async::create();
    let row = db_async::finish(reopened, db_async::insert(reopened, "Reopen", true));
    assert(row.status == q::SUCCEEDED && row.value.status == db_async::Status.Inserted);
    db_async::close(reopened);
    print("bounded async sqlite proof passed");
}
