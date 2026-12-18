import std;
import auth from "../server";
import session_model from "../model";
fn main() {
    let store = auth::Store {};
    let current = auth::get_session(store, "user=7", 100);
}
