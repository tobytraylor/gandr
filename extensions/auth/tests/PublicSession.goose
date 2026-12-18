import std;
import session_model from "../model";
fn main() {
    let session = auth_model::Session {
        user: auth_model::User { id: 7 }, created_at: 100, expires_at: 160,
    };
    let view = auth_model::Current.SignedIn { session: session };
    print("Public session signed in: ", auth_model::signed_in(view));
    print("Public user id: ", session.user.id);
}
