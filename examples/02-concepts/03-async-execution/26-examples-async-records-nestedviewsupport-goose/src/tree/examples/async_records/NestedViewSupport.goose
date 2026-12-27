namespace nested_view_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupValue");
    return async_tasks::request(1, "/nested/view", argument);
}
