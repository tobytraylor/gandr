import std;
import db;
fn main() {
    let database = db::open();
    var inserted = db::MembersRow { label: [0; 128], enabled: true };
    inserted.label[0] = 'M'; inserted.label[1] = 'e'; inserted.label[2] = 'm'; inserted.label_len = 3;
    assert(db::insert_user(database, inserted));
    let table = db::members(); var found = db::MemberLabel {};
    assert(db::select_id_name(database, db::eq(table.member_id, inserted.member_id), found));
    assert(found.member_id == inserted.member_id && found.label_len == 3 && found.label[0] == 'M');
    var update = db::MembersUpdate { label: [0; 128], label_len: 4, enabled: false }; update.label[0] = 'M'; update.label[1] = 'u'; update.label[2] = 't'; update.label[3] = 'e';
    let changed = db::update_user(database, db::eq(table.member_id, inserted.member_id), update); assert(changed.status == db::MutationStatus.Changed);
    let removed = db::delete_user(database, db::eq(table.member_id, inserted.member_id)); assert(removed.status == db::MutationStatus.Changed);
    print("renamed schema proof passed"); db::close(database);
}
