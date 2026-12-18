// Host request mapping; the compiler owns dependency scheduling.
namespace async_checkbox_support;
import std;
import async_tasks;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
