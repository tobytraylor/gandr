namespace solid_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "getProfile");
    var path: u8[>..] = []; format(path, "/release/profile/", argument);
    return async_tasks::request(1, path, argument);
}
