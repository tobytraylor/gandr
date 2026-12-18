import std;
import db_async;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;

fn main() {
    var database = db_async::create();
    let inserted = db_async::finish(database, db_async::insert(database, "Ada", true));
    assert(inserted.status == q::SUCCEEDED && inserted.value.status == db_async::Status.Inserted);
    let changed = db_async::finish(database, db_async::update(database, inserted.value.id, "Grace", false));
    assert(changed.status == q::SUCCEEDED && changed.value.status == db_async::Status.Updated);
    let removed = db_async::finish(database, db_async::delete(database, inserted.value.id));
    assert(removed.status == q::SUCCEEDED && removed.value.status == db_async::Status.Deleted);
    let missing = db_async::finish(database, db_async::delete(database, inserted.value.id));
    assert(missing.status == q::SUCCEEDED && missing.value.status == db_async::Status.Missing);
    db_async::close(database);
    print("async mutation proof passed");
}
