import std;
import db from "../../../build/six-worker/db/generated";

fn set_update_text(out: db::UsersUpdate&, value: const u8[:]) {
    out.name_len = value.len;
    for c, i in value { out.name[i] = c; }
}

fn main() {
    var database = db::open();
    var inserted = db::UsersRow { name: [0; 128], active: true };
    inserted.name_len = 3; inserted.name[0] = 'A'; inserted.name[1] = 'd'; inserted.name[2] = 'a';
    assert(db::insert_user(database, inserted));
    let table = db::users();
    var update = db::UsersUpdate { active: false };
    set_update_text(update, "Grace");
    let changed = db::update_user(database, db::eq(table.id, inserted.id), update);
    assert(changed.status == db::MutationStatus.Changed);
    var row = db::UsersRow {};
    assert(db::select_by_id(database, db::eq(table.id, inserted.id), row));
    assert(row.name[..row.name_len] == "Grace" && !row.active);
    let removed = db::delete_user(database, db::eq(table.id, inserted.id));
    assert(removed.status == db::MutationStatus.Changed);
    let missing = db::delete_user(database, db::eq(table.id, inserted.id));
    assert(missing.status == db::MutationStatus.Missing);
    print("typed sqlite mutation proof passed");
    db::close(database);
}
