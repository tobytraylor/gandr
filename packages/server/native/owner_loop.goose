// Internal native lifecycle for independent Goose worker programs.
// A request/task graph stays in its creating worker; C owns libuv handles.
namespace owner_loop;
import std;
import http_policy;

struct Options {
    port:            i32,
    connections:     i32  = 128,
    deadline_ms:     i64  = 1500,
    auxiliary_limit: i32  = 16,
    brotli:          bool = false,
}
// Buffers belong to the caller, outside any individual handler. Native reply
// calls copy retained bytes before return, so handlers may clear/reuse response.
root struct Workspace { event: u8[>..] = [], response: u8[>..] = [] }
extern fn start_native(port: i32, connections: i32, deadline_ms: i64, auxiliary_limit: i32, features: i32) -> i32 = "r_owner_start";
extern fn stop() -> i32 = "r_owner_stop";
extern fn finish() -> i32 = "r_finish";

fn start(options: Options) -> i32 {
    return start_native(options.port, options.connections, options.deadline_ms, options.auxiliary_limit, if options.brotli { 2 } else { 0 });
}
fn next() -> i32 { return http_policy::next(); }
