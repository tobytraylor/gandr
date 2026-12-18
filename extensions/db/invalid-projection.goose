import std;
import db;
fn main() {
    let database = db::open(); let table = db::users(); var row = db::UserIdName {};
    db::select_id_name(database, db::eq(table.id, 1), row);
    print(row.active);
}
