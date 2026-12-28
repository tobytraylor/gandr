import db from "../../../build/six-worker/db/generated";
fn main() {
    var database = db::open();
    let table = db::users();
    let result = db::update_user(database, db::eq(table.id, 1), db::UsersRow {});
}
