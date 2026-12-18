namespace dashboard_model_support;
import std;
import async_tasks;
// Native-only fixture capability, deliberately absent from browser dependency closure.
const PRIVATE_BACKEND_MARKER = "GANDR_PRIVATE_DASHBOARD_BACKEND_b133";
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "backendNumber");
    var path: u8[>..] = []; format(path, "/apps/dashboard/backend/", argument);
    return async_tasks::request(1, path, argument);
}
