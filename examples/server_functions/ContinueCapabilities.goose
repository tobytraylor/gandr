// Deterministic native adapter for the B004 public server-function proof.
namespace continue_server_support;
import std;
import async_tasks;
const CONTINUE_SERVER_BACKEND_MARKER = "CONTINUE_SERVER_BACKEND_9c20";
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupNumber");
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
