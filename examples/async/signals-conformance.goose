import std;
import os;
import async_signal_model;
import async_signal_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = async_signal_model; namespace owner = async_signal_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, out: q::Work[>..]&) {
    out.clear(); loop { let work, ok = owner::take_work(m); if !ok { break; } if work.kind == q::START { out.push(work); } }
}
fn answer(m: owner::Owner&, work: q::Work) {
    var bytes: u8[>..] = []; format(bytes, work.request.key); assert(owner::complete(m, work.ticket, 200, bytes));
}
fn ready() -> owner::Owner {
    var m = owner::begin(); assert(!m.has_view && !model::valid(m.published));
    assert(owner::stage(m, 0) == 0); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 4);
    for i in 4 { answer(m, work[3 - i]); if i < 3 { assert(!m.has_view); } }
    assert(m.has_view && m.status == q::SUCCEEDED && model::valid(m.published));
    assert(m.published.v0 == 17 && m.published.v1 == 70 && m.published.v2 == 110 && m.published.v3 == 180 && m.published.v4 == 360);
    return m;
}
fn main() {
    var m = ready(); print("PASS initial async signals fan out and become renderable only as a coherent ready state");
    let argv = args();
    if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var invalid_ready = m.published; invalid_ready.ready = 0; let image: model::State[1] = [invalid_ready]; assert(write_file(argv[2], image.to_bytes())); }
    if argv.len > 3 { var invalid_schema = m.published; invalid_schema.schema = 0; let image: model::State[1] = [invalid_schema]; assert(write_file(argv[3], image.to_bytes())); }
    var work: q::Work[>..] = []; gather(m, work); owner::published(m);
    owner::stage(m, 0); assert(m.published.v0 == 17 && m.writes.mask != 0); owner::flush(m); gather(m, work); assert(work.len == 4 && m.status == q::PENDING);
    assert(m.published.v0 == 17 && m.published.v3 == 180);
    for i in 3 { answer(m, work[i]); assert(m.published.v0 == 17 && m.published.v3 == 180); }
    answer(m, work[3]); assert(m.published.v0 == 18 && m.published.v3 == 188 && m.published.v4 == 376);
    print("PASS source writes, both async results and downstream memos publish one complete frame");
    gather(m, work); owner::published(m); owner::stage(m, 0); owner::flush(m); gather(m, work); let stale = work[0];
    owner::stage(m, 0); owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 4 && m.writes.p0 == 21 && m.published.v0 == 18);
    assert(!owner::complete(m, stale.ticket, 200, "999"));
    for w in work { answer(m, w); } assert(m.published.v0 == 21 && m.published.v3 == 212);
    print("PASS compound writes accumulate across held frames and superseded callbacks cannot publish");
    gather(m, work); owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 4);
    assert(owner::complete(m, work[0].ticket, 500, "")); assert(m.status == q::FAILED && m.published.v0 == 21 && m.published.v3 == 212);
    let failed = work[1]; owner::stage(m, 3); owner::flush(m); gather(m, work); assert(work.len == 4);
    assert(!owner::complete(m, failed.ticket, 200, "999")); for w in work { answer(m, w); }
    assert(m.status == q::SUCCEEDED && m.published.v0 == 40 && m.published.v3 == 364);
    print("PASS failed refresh retains the coherent view and a new input can recover");
    gather(m, work); owner::stage(m, 0); owner::flush(m); gather(m, work); let late = work[0]; owner::dispose(m);
    assert(m.closed && !owner::complete(m, late.ticket, 200, "999"));
    print("PASS owner disposal cancels all pending signal computations and blocks late publication");
    m = owner::restore(ready().published); gather(m, work); assert(work.len == 0 && m.status == q::SUCCEEDED);
    print("PASS a validated completed image resumes without re-fetching");
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 4);
    assert(owner::advance(m, 1000)); assert(m.status == q::TIMED_OUT && m.published.v0 == 17);
    print("PASS refresh deadline preserves the prior ready view");
    var corrupt = ready().published; corrupt.ready = 0; m = owner::restore(corrupt); assert(m.closed && !m.has_view);
    print("PASS snapshots with unresolved async fields fail validation");
    m = ready(); gather(m, work); owner::stage(m, 5); owner::flush(m); gather(m, work);
    for w in work { answer(m, w); } assert(m.published.v0 == 18);
    gather(m, work); owner::stage(m, 7); owner::flush(m); gather(m, work); for w in work { answer(m, w); }
    assert(m.published.v0 == 19 && m.published.v5 == 18);
    gather(m, work); owner::stage(m, 8); owner::flush(m); gather(m, work); for w in work { answer(m, w); }
    assert(m.published.v0 == 20 && m.published.v5 == 20);
    print("PASS ordinary RHS reads remain committed and latest previews queued source values");
    gather(m, work); owner::stage(m, 0); owner::flush(m); gather(m, work); let abandoned = work[0];
    owner::stage(m, 6); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.status == q::SUCCEEDED && m.published.v0 == 20 && m.writes.mask == 0);
    assert(!owner::complete(m, abandoned.ticket, 200, "999"));
    print("PASS restoring the published input abandons held work without another request");
    m = ready(); gather(m, work); owner::stage(m, 0); owner::flush(m); gather(m, work);
    owner::stage(m, 0); // A completion arriving before the next flush must not clear this write.
    for w in work { answer(m, w); } assert(m.published.v0 == 17 && m.writes.p0 == 19);
    owner::flush(m); gather(m, work); assert(work.len == 4); for w in work { answer(m, w); }
    assert(m.published.v0 == 19 && m.published.v3 == 196);
    print("PASS async completion cannot publish over or discard a newer unflushed write");
}
