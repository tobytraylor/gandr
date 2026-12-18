// Host request mapping for the bounded async choice example.
namespace async_choice_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
