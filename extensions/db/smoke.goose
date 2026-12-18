import std;
import db;
fn main() {
    let database = db::open();
    var inserted = db::UsersRow { name: [0; 128], active: true };
    inserted.name[0] = 'A'; inserted.name[1] = 'd'; inserted.name[2] = 'a'; inserted.name_len = 3;
    assert(db::insert_user(database, inserted));
    let table = db::users(); var found = db::UsersRow {};
    assert(db::select_by_id(database, db::eq(table.id, inserted.id), found));
    assert(found.id == inserted.id && found.active && found.name_len == 3 && found.name[0] == 'A');
    var summary = db::UserIdName {};
    assert(db::select_id_name(database, db::eq(table.id, inserted.id), summary));
    assert(summary.id == inserted.id && summary.name_len == 3 && summary.name[2] == 'a');
    print("typed sqlite proof passed"); db::close(database);
}
