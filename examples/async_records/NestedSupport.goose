namespace nested_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "fetchValue");
    return async_tasks::request(1, "/nested/value", argument);
}
