import std;
import auth from "../../server";
import email_provider from "../../providers/email";
import session_model from "../../model";
import async_tasks from "../../../../packages/runtime/tasks";
namespace p = auth_email;
namespace q = async_tasks;
const PASSWORD: const u8[:] = "a long demonstration password";

fn registered(provider: p::Provider&, email: const u8[:], password: const u8[:] = PASSWORD) -> p::Result {
    let task = p::sign_up_email(provider, email, password); let result = p::finish(provider, task);
    assert(result.status == q::SUCCEEDED && result.value.status == p::Status.Registered); return result.value;
}
fn session_count(provider: const p::Provider&) -> i64 {
    var count: i64 = 0; for entry in provider.sessions.entries { if entry.active { count++; } } return count;
}
fn main() {
    var provider = p::create(); assert(provider.available);
    var backend: u8[64] = [0; 64]; let version_len = p::auth_password_version(backend);
    assert(version_len > 0); print("BACKEND libsodium=", backend[..version_len]);
    var secret: u8[256] = [0; 256]; for c, i in PASSWORD { secret[i] = c; }
    let signup = p::sign_up_email(provider, "ADA@example.test", secret[..PASSWORD.len]);
    assert(p::read(provider, signup).status == q::PENDING);
    for i in PASSWORD.len { secret[i] = 'x'; }
    let enrolled = p::finish(provider, signup);
    assert(enrolled.status == q::SUCCEEDED && enrolled.value.status == p::Status.Registered);
    assert(enrolled.value.user.id == 1);
    print("PASS signup copies inputs, hashes off-thread and assigns identity internally");

    let login = p::sign_in_email(provider, "ada@example.test", PASSWORD, 100, 60);
    let signed_in = p::finish(provider, login);
    assert(signed_in.status == q::SUCCEEDED && signed_in.value.status == p::Status.SignedIn);
    let ticket = signed_in.value.ticket;
    let current = p::get_session(provider, ticket.token, 110);
    match current { SignedIn value => { assert(value.session.user.id == enrolled.value.user.id); }, _ => { assert(false); } }
    assert(!auth_model::signed_in(p::get_session(provider, ticket.token, 160)));
    print("PASS stored credentials authorize the matching native session");

    let bad = p::sign_in_email(provider, "ada@example.test", "an incorrect demonstration password", 110);
    let bad_result = p::finish(provider, bad);
    let unknown = p::sign_in_email(provider, "nobody@example.test", PASSWORD, 110);
    let unknown_result = p::finish(provider, unknown);
    assert(bad_result.status == q::SUCCEEDED && unknown_result.status == q::SUCCEEDED);
    assert(bad_result.value.status == p::Status.Rejected && unknown_result.value.status == p::Status.Rejected);
    assert(bad_result.value.user.id == 0 && unknown_result.value.user.id == 0 && session_count(provider) == 1);
    assert(auth_model::signed_in(p::get_session(provider, ticket.token, 110)));
    print("PASS wrong and unknown credentials share rejection without issuing sessions");

    let duplicate = p::sign_up_email(provider, "ada@example.test", PASSWORD);
    let dup = p::finish(provider, duplicate); assert(dup.value.status == p::Status.AccountUnavailable);
    let short = p::sign_up_email(provider, "short@example.test", "too short");
    let invalid = p::finish(provider, short); assert(invalid.value.status == p::Status.InvalidInput);
    let unicode = registered(provider, "unicode@example.test", "十五文字以上の長い合言葉を使います");
    assert(unicode.user.id == 2);
    print("PASS normalized addresses, password policy and UTF-8 enrollment work");

    let cancelled_signup = p::sign_up_email(provider, "cancelled@example.test", PASSWORD);
    p::auth_password_tick(1); // Complete native work before allowing Goose publication.
    assert(p::cancel(provider, cancelled_signup));
    let cancelled = p::finish(provider, cancelled_signup); assert(cancelled.status == q::CANCELLED);
    let email, valid = p::email_address("cancelled@example.test"); assert(valid && p::find_account(provider, email) == -1);
    let cancelled_login = p::sign_in_email(provider, "ada@example.test", PASSWORD, 110);
    p::auth_password_tick(1); assert(p::cancel(provider, cancelled_login));
    let no_login = p::finish(provider, cancelled_login);
    assert(no_login.status == q::CANCELLED && session_count(provider) == 1);
    print("PASS cancelled late completions cannot enroll or create sessions");

    assert(p::sign_out(provider, ticket.token));
    assert(!auth_model::signed_in(p::get_session(provider, ticket.token, 110)));
    let pending = p::sign_in_email(provider, "ada@example.test", PASSWORD, 110);
    p::close(provider); assert(p::read(provider, pending).status == q::CANCELLED);
    assert(session_count(provider) == 0 && p::auth_password_busy() == 0);
    print("PASS sign-out and disposal drain owned work and reject publication");

    var first = p::create(); var second = p::create(); var third = p::create();
    let a = p::sign_up_email(first, "first@example.test", PASSWORD);
    let b = p::sign_up_email(second, "second@example.test", PASSWORD);
    assert(p::auth_password_busy() == 2);
    let c = p::sign_up_email(third, "third@example.test", PASSWORD);
    let denied = p::finish(third, c);
    assert(denied.status == q::FAILED && denied.error.kind == q::CAPACITY);
    let done_a = p::finish(first, a); let done_b = p::finish(second, b);
    assert(done_a.value.status == p::Status.Registered && done_b.value.status == p::Status.Registered);
    p::close(first); p::close(second); p::close(third);
    assert(p::auth_password_busy() == 0 && p::auth_password_peak() == 2 && p::auth_password_off_owner() > 0);
    print("PASS global worker admission is bounded and hashing runs off owner thread");
}
