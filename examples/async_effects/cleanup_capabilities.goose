namespace async_cleanup_support;
import std;
import async_tasks;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/cleanup/", argument);
    return async_tasks::request(1, path, argument);
}

fn subscribe(value: i64) -> i64 { print("subscribe=", value); return value; }
fn unsubscribe(handle: i64, captured: i64) { print("unsubscribe=", handle, ":", captured); }
