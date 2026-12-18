namespace database_model_support;
import std;
import db_async from "../../extensions/db/async";
import db_reactor from "../../extensions/db/reactor";
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import database_model_native_values;
namespace q = async_tasks;
namespace av = async_values;
namespace values = database_model_native_values;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_request_alive(id: i64) -> bool;
extern fn r_host_complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool;
var host:         db_reactor::Host;
var seeds:        q::Task<db_async::Result>[2];
var seeded:       bool[2] = [false; 2];
var seed_started: bool[2] = [false; 2];
var initialized = false;
var failed = false;
fn initialize() {
    if initialized { return; }
    host = db_reactor::create(); initialized = true;
    if host.database.closed { failed = true; return; }
    seeds[0] = db_async::insert(host.database, "Ada", true);
    seed_started[0] = true;
}
fn ready() -> bool { return initialized && !failed && seeded[0] && seeded[1]; }
fn request(name: const u8[:], argument: i64) -> q::Request {
    assert(name == "selectUser"); return q::request(16, "", argument);
}
fn start(id: i64, tag: i32, port: i32, work: q::Request) -> bool {
    if work.operation == 1 { return r_get(id, tag, port, work.bytes[..work.size]); }
    if work.operation != 16 || !ready() || !r_request_alive(id) { return false; }
    return db_reactor::start_find(host, id, tag, work.key);
}
fn cancel(id: i64, tag: i32) -> bool {
    if initialized && db_reactor::cancel(host, id, tag) { return true; }
    return r_cancel(id, tag);
}
fn poll() {
    if !initialized { return; }
    for entry in host.pending { if entry.owner != 0 && !r_request_alive(entry.owner) { db_reactor::cancel(host, entry.owner, entry.tag); } }
    db_reactor::service(host);
    for task, i in seeds {
        if seeded[i] || !seed_started[i] { continue; }
        let result = db_async::read(host.database, task);
        if result.status == q::PENDING { continue; }
        seeded[i] = true;
        if result.status != q::SUCCEEDED || result.value.status != db_async::Status.Inserted { failed = true; }
        if task.admission.kind == 0 { db_async::release(host.database, task); }
        // Seed sequentially so public lookup IDs are deterministic across workers.
        if i == 0 && !failed { seeds[1] = db_async::insert(host.database, "Grace 🪿", false); seed_started[1] = true; }
    }
    loop {
        let completion, ok = db_reactor::take(host); if !ok { break; }
        if !r_request_alive(completion.owner) { db_reactor::cancel(host, completion.owner, completion.tag); continue; }
        var body: u8[>..] = []; var status: i32 = 500;
        let result = completion.result;
        if result.status == q::SUCCEEDED && (result.value.status == db_async::Status.Found || result.value.status == db_async::Status.Missing) {
            let row = result.value;
            let value = values::Record_User { id: row.id, name: av::text(row.name[..row.name_len]), active: row.active, found: row.status == db_async::Status.Found };
            if values::encode_Record_User(body, value) { status = 200; }
        }
        if !r_host_complete(completion.owner, completion.tag, status, body) { break; }
        assert(db_reactor::acknowledge(host, completion.owner, completion.tag));
    }
}
fn closed(id: i64) { if initialized { db_reactor::cancel(host, id, -1); } }
fn shutdown() { if initialized { assert(db_reactor::close_ready(host)); initialized = false; } }
