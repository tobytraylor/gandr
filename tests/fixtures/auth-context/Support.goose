namespace auth_context_support;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    return async_tasks::request(1, "held", argument);
}
fn context_user_id(id: i64) -> i64 { return id; }
fn context_authenticated(id: i64) -> bool { return id > 0; }
fn context_valid(id: i64, port: i32) -> bool { return id > 0 && port > 0; }
