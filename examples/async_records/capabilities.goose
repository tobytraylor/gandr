// Native-only capability adapter. No database driver is selected by this demo.
namespace record_function_model_support;
import std;
import async_tasks;
const BACKEND_MARKER = "RECORD_SERVER_ONLY_CAPABILITY_7d10b336";
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupNumber");
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
