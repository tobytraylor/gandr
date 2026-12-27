import std;
import auth from "../../server";
import email_provider from "../../providers/email";
import session_model from "../../model";
import async_tasks from "../../../../packages/runtime/tasks";

fn main() {
    var provider = auth_email::create();
    // Demonstration credentials in an ephemeral store; no email is sent.
    let password = "a long demonstration password";
    let registration = auth_email::sign_up_email(provider, "ada@example.test", password);
    let registered = auth_email::finish(provider, registration);
    assert(registered.status == async_tasks::SUCCEEDED &&
        registered.value.status == auth_email::Status.Registered);
    print("Account enrolled");

    let attempt = auth_email::sign_in_email(provider, "ada@example.test", password, 100, 60);
    let signed_in = auth_email::finish(provider, attempt);
    assert(signed_in.status == async_tasks::SUCCEEDED &&
        signed_in.value.status == auth_email::Status.SignedIn);
    let ticket = signed_in.value.ticket;
    assert(auth_model::signed_in(auth_email::get_session(provider, ticket.token, 110)));
    print("Password verified; session active");

    let wrong = auth_email::sign_in_email(provider, "ada@example.test", "a different incorrect password", 110);
    let rejected = auth_email::finish(provider, wrong);
    assert(rejected.status == async_tasks::SUCCEEDED &&
        rejected.value.status == auth_email::Status.Rejected);
    print("Wrong password rejected");
    assert(auth_email::sign_out(provider, ticket.token));
    assert(!auth_model::signed_in(auth_email::get_session(provider, ticket.token, 110)));
    print("Signed out");
    auth_email::close(provider);
}
