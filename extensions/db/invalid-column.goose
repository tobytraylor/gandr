import std;
import db;
fn main() {
    let database = db::open(); let table = db::users(); var found = db::UsersRow {};
    db::select_by_id(database, db::eq(table.name, 1), found);
}
