// Appended to the canonical application host only for an explicit workers>1
// build. It reuses the same request/document code and flat asset globals.
extern fn r_application_group_create(port: i32, workers: i32, capacity: i32) -> i64;
extern fn r_application_group_run(group: i64) -> i32;
extern fn r_application_group_stop(group: i64) -> i32;
extern fn r_application_group_destroy(group: i64) -> i32;
extern fn r_application_worker_start(group: i64, index: i32, deadline_ms: i64, auxiliary_limit: i32) -> i32;

struct ApplicationWorkerReady { index: i32, status: i32 }

thread_fn application_worker(group: i64, index: i32) {
    let code = r_application_worker_start(group, index, 1500, max(1, 16 / APPLICATION_WORKERS));
    assert(qput(ApplicationWorkerReady { index: index, status: code }));
    if code != 0 { return; }
    var output = gzip_response::Workspace {};
    var data: u8[>..] = [];
    loop {
        let event = http_policy::next(); if event == 0 { break; }
        if event != 1 { continue; }
        let id = r_id(); data.clear(); r_data(data);
        request(output, id, data);
    }
    assert(r_finish() == 0);
}

fn main() {
    let argv = args(); var port: i64 = 5590; var capacity: i64 = 8192;
    if argv.len > 1 { let n, ok = parse_int(argv[1]); assert(ok); port = n; }
    if argv.len > 2 { let n, ok = parse_int(argv[2]); assert(ok); capacity = n; }
    assert(local_ports::valid(port) && APPLICATION_WORKERS >= 2 && APPLICATION_WORKERS <= 16 && capacity >= APPLICATION_WORKERS && capacity <= 8192);
    var mode: u8[>..] = [];
    if env("GANDR_DEV_MODE", mode) && mode == "1" { abort("application workers require a non-watch native build"); }
    load_assets();
    let group = r_application_group_create(port as i32, APPLICATION_WORKERS, capacity as i32);
    if group < 1 { abort(str("Cannot start Gandr worker group (native error ", group, "); DB/auth providers are not supported in multi-worker mode")); }
    qlimit<ApplicationWorkerReady>(APPLICATION_WORKERS);
    var threads: i64[>..] = [];
    for i in 0..APPLICATION_WORKERS { threads.push(thread_spawn(application_worker, group, i)); }
    var ready: bool[16] = [false; 16]; var success = true;
    let deadline = clock_ns() + 10000000000;
    for i in 0..APPLICATION_WORKERS {
        let remaining = max(1, (deadline - clock_ns()) / 1000000);
        let message, received = qget<ApplicationWorkerReady>(remaining);
        if !received || message.index < 0 || message.index >= APPLICATION_WORKERS { success = false; break; }
        if ready[message.index] || message.status != 0 { success = false; }
        ready[message.index] = true;
    }
    if !success { assert(r_application_group_stop(group) == 0); }
    else { print("Gandr application on http://127.0.0.1:", port, " with ", APPLICATION_WORKERS, " independent workers"); }
    let run_status = r_application_group_run(group);
    for id in threads { if !thread_wait(id) { success = false; } }
    assert(r_application_group_destroy(group) == 0);
    if !success || run_status != 0 { abort("Gandr application worker startup or shutdown failed"); }
}
