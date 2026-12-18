import std;
import auth from "../../server";
import email_provider from "../../providers/email";
import session_model from "../../model";
import async_tasks from "../../../../packages/runtime/tasks";
fn main() {
    var provider = auth_email::create();
    let task = auth_email::sign_in_email(provider, "ada@example.test", 123, 100);
}
