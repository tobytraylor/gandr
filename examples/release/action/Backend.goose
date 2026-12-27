namespace solid_model_support;
import std;
import async_tasks;
fn persistCount(value: i64) -> i64 { return value * 10; }
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "beforePersist" || name == "persistCount" || name == "saveCount");
    var path: u8[>..] = []; format(path, "/release/action/", argument);
    return async_tasks::request(1, path, argument);
}
