namespace two_errored_model_support;
import std;
import async_tasks;

fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupNumber");
    var path: u8[>..] = [];
    format(path, "/two-errored/input/", argument);
    return async_tasks::request(1, path, argument);
}
