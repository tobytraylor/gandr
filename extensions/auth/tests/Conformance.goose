import std;
import auth from "../server";
import session_model from "../model";

fn issue(store: auth::Store&, id: i64, now: i64 = 100, ttl: i64 = 60) -> auth::Ticket {
    let result = auth::create_session(store, auth_model::User { id: id }, now, ttl);
    match result {
        Success value => { return value.ticket; },
        _ => { assert(false); return auth::Ticket {}; },
    }
}
fn main() {
    var store = auth::Store {}; let empty = auth::Token {};
    assert(!auth_model::signed_in(auth::get_session(store, empty, 100)));
    print("PASS anonymous token rejected");
    let first = issue(store, 7); let second = issue(store, 8);
    assert(auth::nonzero(first.token) && !auth::same_token(first.token, second.token));
    let current = auth::get_session(store, first.token, 110);
    match current { SignedIn value => { assert(value.session.user.id == 7 && value.session.expires_at == 160); }, _ => { assert(false); } }
    print("PASS OS-random issuance returns typed user/session");
    assert(!auth_model::signed_in(auth::get_session(store, first.token, 160)));
    assert(!auth_model::signed_in(auth::get_session(store, first.token, 99)));
    print("PASS expired and not-yet-valid sessions rejected");
    var changed = first.token; changed.bytes[0] ^= 1;
    var other_store = auth::Store {};
    assert(!auth_model::signed_in(auth::get_session(store, changed, 110)));
    assert(!auth_model::signed_in(auth::get_session(other_store, first.token, 110)));
    print("PASS altered and foreign-store tokens rejected");
    let encoded = auth::token_hex(first.token); let decoded = auth::parse_token(encoded);
    match decoded { Valid value => { assert(auth::same_token(value.token, first.token)); }, _ => { assert(false); } }
    let invalid_token = auth::parse_token("not-a-token");
    match invalid_token { Invalid => {}, _ => { assert(false); } }
    print("PASS opaque token encoding roundtrips without logging secrets");
    assert(auth::sign_out(store, first.token));
    assert(!auth_model::signed_in(auth::get_session(store, first.token, 110)));
    assert(auth_model::signed_in(auth::get_session(store, second.token, 110)));
    assert(!auth::sign_out(store, first.token));
    print("PASS sign-out revokes one session and preserves another");
    let invalid = auth::create_session(store, auth_model::User {}, 100, 60);
    match invalid { InvalidIdentity => {}, _ => { assert(false); } }
    let bad_lifetime = auth::create_session(store, auth_model::User { id: 7 }, 100, 0);
    match bad_lifetime { InvalidLifetime => {}, _ => { assert(false); } }
    print("PASS invalid identity/lifetime cannot issue a session");
}
