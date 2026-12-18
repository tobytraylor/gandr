import std;
import db_async;
import db from "../../../build/packages/db";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;

fn main() {
    var database = db_async::create();
    assert(!database.closed);

    let insertion = db_async::insert(database, "Ada", true);
    assert(db_async::read(database, insertion).status == q::PENDING);
    let inserted = db_async::finish(database, insertion);
    assert(inserted.status == q::SUCCEEDED);
    assert(inserted.value.status == db_async::Status.Inserted);

    let lookup = db_async::find(database, inserted.value.id);
    let selected = db_async::finish(database, lookup);
    assert(selected.status == q::SUCCEEDED);
    assert(selected.value.status == db_async::Status.Found);
    assert(selected.value.name_len == 3);

    db_async::close(database);
    print("Loaded: ", selected.value.name[..selected.value.name_len]);
    print("Active: ", selected.value.active);
}
