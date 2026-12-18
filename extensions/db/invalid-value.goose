import std;
import db;
fn main() {
    let table = db::users();
    // Deliberately invalid: the id column accepts an i64 value only.
    let predicate = db::eq(table.id, true);
}
