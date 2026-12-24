// Deterministic native adapter for the B004 continuation proof.
namespace continue_action_support;
import std;
import async_tasks;
const CONTINUE_BACKEND_MARKER = "CONTINUE_ACTION_BACKEND_4a31";
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupNumber");
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
