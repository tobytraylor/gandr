namespace async_string_effects_support;
import std;
import async_tasks;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/compiled-async/effect-string/", argument);
    return async_tasks::request(1, path, argument);
}

fn observe_text(value: const u8[:], suffix: const u8[:], input: i64) {
    print("effect-text=", value, ";suffix=", suffix, ";value=", input);
}

fn observe_flag(value: bool, input: i64) {
    print("effect-flag=", value, ";value=", input);
}
