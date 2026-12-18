// Public session data. No bearer tokens, credentials or store entries.
namespace auth_model;
import std;

struct User { id: i64 = 0 }
struct Session {
    user:       User = User {},
    created_at: i64  = 0,
    expires_at: i64  = 0,
}
enum Current { SignedOut, SignedIn { session: Session } }

fn signed_in(current: Current) -> bool {
    match current { SignedIn => { return true; }, SignedOut => { return false; } }
}
