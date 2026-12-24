namespace async_effects_support;
import std;
import async_tasks;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/effect/", argument);
    return async_tasks::request(1, path, argument);
}

fn observe_value(value: i64) {
    print("effect-value=", value);
}

fn observe_flag(value: bool) {
    print("effect-flag=", value);
}

fn observe_pair(value: i64, flag: bool) {
    print("effect-pair=", value, ":", flag);
}

fn acquire(value: i64) -> i64 { return value; }
fn release_handle(value: i64) { print("released=", value); }
