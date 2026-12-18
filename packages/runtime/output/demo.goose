// Explicit producer frames: reference runtime slice, not automatic GSX lowering.
namespace region_demo;
import std;
import regions;
import renderer;
import async_tasks from "../tasks";
namespace r = regions;
namespace q = async_tasks;
struct Frame {
    kind:    i32             = 0, pc: i32 = 0, count: i32 = 0,
    first:   r::OutputHandle = r::OutputHandle {}, second: r::OutputHandle = r::OutputHandle {},
    tasks:   q::Task<i64>[2] = [q::Task<i64> {}; 2],
    leases:  r::Lease[2]     = [r::Lease {}; 2],
    started: bool[2]         = [false; 2], completed: bool[2] = [false; 2],
    values:  i64[2]          = [0; 2],
}
struct IO { scope: q::Scope, numbers: q::Store<i64>, mode: i32 = 0 }
struct Model {
    runtime: r::Runtime, frames: r::Frames<Frame>, io: IO,
    view:    region_renderer::Renderer,
    root:    r::OutputHandle, body: r::OutputHandle, profile: r::OutputHandle, orders: r::OutputHandle,
}
fn init(s: r::Runtime&, h: r::OutputHandle, kind: i32) -> Frame { Frame { kind: kind } }
fn begin(now: i64 = 0, wait: i64 = 50, io_limit: i32 = 3, mode: i32 = 0) -> Model {
    var s = r::runtime(r::Config { regions: 8, items: 12, bytes: 1920, per_region: 2, io: io_limit });
    var pool = r::frames(s, Frame {}); var scope = q::scope(); q::advance(scope, now);
    let values = q::store(scope, 0 as i64);
    let root = r::output(s, pool, r::OutputHandle {}, 0, init);
    let body = r::output(s, pool, root, 1, init);
    let profile = r::output(s, pool, body, 2, init);
    let orders = r::output(s, pool, body, 3, init);
    pool.values[root.slot].first = body;
    pool.values[body.slot].first = profile; pool.values[body.slot].second = orders;
    return Model { runtime: s, frames: pool, io: IO { scope: scope, numbers: values, mode: mode },
        view: region_renderer::renderer(s, root, now, wait), root: root, body: body, profile: profile, orders: orders };
}
fn issue(s: r::Runtime&, f: Frame&, h: r::OutputHandle, io: IO&) -> bool {
    let count = if f.kind == 2 { 2 } else { 1 };
    for i in count {
        if f.started[i] { continue; }
        let lease = r::acquire(s, h); if lease.slot < 0 { return false; }
        let key = if f.kind == 3 { 2 } else { i };
        let path = if io.mode == 1 && key == 0 { "/source/fail" } else if io.mode == 2 && key == 0 { "/source/hang" }
            else if key == 0 { "/source/a" } else { "/source/b" };
        let task = q::start(io.scope, io.numbers, q::request(1, path, key), 2000);
        if task.admission.kind != 0 { r::release(s, lease); r::fail(s, h, task.admission.kind); return false; }
        f.tasks[i] = task; f.leases[i] = lease; f.started[i] = true;
    }
    return true;
}
fn step(s: r::Runtime&, f: Frame&, h: r::OutputHandle, io: IO&) {
    var n = r::Node {};
    if f.kind == 0 { n = r::child(f.first, r::MAIN); }
    else if f.kind == 1 {
        if f.pc == 0 { n = r::text("Dashboard", r::H1); }
        else if f.pc == 1 { n = r::text("Your account overview.", r::P); }
        else if f.pc == 2 { n = r::child(f.first); }
        else if f.pc == 3 { n = r::child(f.second); }
        else { n = r::text("Example Company", r::FOOTER); }
    } else {
        // Drain accepted completions before trying to admit further operations:
        // otherwise a frame with one permit could wait forever for its second.
        let count = if f.kind == 2 { 2 } else { 1 };
        for i in count {
            if !f.started[i] || f.completed[i] { continue; }
            let value = q::read(io.scope, io.numbers, f.tasks[i]);
            if value.status == q::PENDING { continue; }
            r::release(s, f.leases[i]);
            if value.status != q::SUCCEEDED { r::fail(s, h, value.error.kind); return; }
            f.values[i] = value.value; f.completed[i] = true;
            q::release(io.scope, io.numbers, f.tasks[i]);
        }
        if !issue(s, f, h, io) { return; }
        for i in count { if !f.completed[i] { return; } }
        let label = if f.kind == 2 { str("User ", f.values[0], " / badge ", f.values[1]) } else { str("Orders: ", f.values[0]) };
        n = r::text(label, r::SECTION);
    }
    let result = r::emit(s, h, n);
    if result == r::OK {
        f.pc++;
        if f.kind != 1 || f.pc == 5 { r::finish(s, h); } else { r::wake(s, h); }
    } else if result != r::BLOCKED { r::fail(s, h, result); }
}
fn cleanup(m: Model&) {
    for i in m.runtime.count {
        let state = m.runtime.entries[i].state;
        if state != r::FAILED && state != r::CANCELLED { continue; }
        for j in 2 {
            if m.frames.values[i].started[j] && !m.frames.values[i].completed[j] {
                q::cancel(m.io.scope, m.frames.values[i].tasks[j]);
                q::release(m.io.scope, m.io.numbers, m.frames.values[i].tasks[j]);
                m.frames.values[i].completed[j] = true;
            }
        }
    }
}
fn pump(m: Model&, budget: i32 = 64) -> i32 {
    let turns = r::service(m.runtime, m.frames, m.io, budget, step); cleanup(m); return turns;
}
fn receive(m: Model&, t: q::Token, status: i32, bytes: const u8[:]) -> bool {
    if !q::accepts(m.io.scope, t) { return false; }
    var accepted = false;
    if status == 200 {
        let value, ok = parse_int(bytes);
        accepted = if ok { q::resolve(m.io.scope, m.io.numbers, t, value) }
            else { q::reject(m.io.scope, t, q::Error { kind: q::DECODE }) };
    } else { accepted = q::reject(m.io.scope, t, q::Error { kind: q::TRANSPORT, code: status }); }
    for i in m.runtime.count { for j in 2 {
        if m.frames.values[i].started[j] && q::same(m.frames.values[i].tasks[j].ticket, t) {
            r::wake(m.runtime, r::OutputHandle { owner: m.runtime.owner, slot: i });
        }
    } }
    pump(m); return accepted;
}
fn advance(m: Model&, now: i64) -> bool {
    if !q::advance(m.io.scope, now) { return false; }
    for i in m.runtime.count { if m.frames.values[i].kind >= 2 { r::wake(m.runtime, r::OutputHandle { owner: m.runtime.owner, slot: i }); } }
    pump(m); return true;
}
fn dispose(m: Model&) { r::dispose(m.runtime); cleanup(m); q::dispose(m.io.scope); }
