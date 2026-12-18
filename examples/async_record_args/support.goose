namespace async_record_args_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "fetchNumber");
    return async_tasks::request(1, "local-record-argument", argument);
}
