import std;
import auth from "../server";
import session_model from "../model";

fn main() {
    var sessions = auth::Store {};
    // Trusted-identity fixture: no password, OAuth or passkey verification here.
    let user = auth_model::User { id: 7 };
    let created = auth::create_session(sessions, user, 100, 60);
    match created {
        Success value => {
            let ticket = value.ticket;
            let current = auth::get_session(sessions, ticket.token, 110);
            assert(auth_model::signed_in(current));
            print("Session active: ", auth_model::signed_in(current));
            assert(!auth_model::signed_in(auth::get_session(sessions, ticket.token, 160)));
            print("Expired session rejected");
            assert(auth::sign_out(sessions, ticket.token));
            assert(!auth_model::signed_in(auth::get_session(sessions, ticket.token, 110)));
            print("Signed out: true");
        },
        _ => { assert(false); },
    }
}
