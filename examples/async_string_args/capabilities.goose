namespace async_string_args_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/async-string-args/input/", argument);
    return async_tasks::request(1, path, argument);
}
