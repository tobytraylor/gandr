namespace optimistic_action_model_support;
import std;
import async_tasks;

var saved: i64 = 0;
var calls: i64 = 0;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/optimistic-action/input/", argument);
    return async_tasks::request(1, path, argument);
}

fn persistCount(value: i64) -> i64 {
    calls++;
    saved = value * 10;
    return saved;
}
