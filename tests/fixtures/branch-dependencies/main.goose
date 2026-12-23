import std;
import os;
import branch_model_owner from "../../../build/branch-dependencies";
import branch_model_owner.branch_model;
import async_tasks from "../../../packages/runtime/tasks";
namespace owner = branch_model_owner; namespace model = branch_model; namespace q = async_tasks;
fn gather(m: owner::Owner&, out: q::Work[>..]&) { out.clear(); loop { let work, ok = owner::take_work(m); if !ok { break; } out.push(work); } }
fn answer(m: owner::Owner&, work: q::Work) { var bytes: u8[>..] = []; format(bytes, work.request.key); assert(owner::complete(m, work.ticket, 200, bytes)); loop { let cleanup, ok = owner::take_work(m); if !ok { break; } assert(cleanup.kind != q::START); } }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].kind == q::START && work[0].request.key == 1);
    answer(m, work[0]); assert(m.status == q::SUCCEEDED && m.published.v3 == 10);
    let argv = args(); if argv.len > 1 { var image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    print("PASS initial dispatch starts only the selected branch");
    owner::stage(m, 2); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.published.v2 == 21 && m.published.v3 == 10);
    print("PASS inactive input publishes without a new request");
    owner::stage(m, 1); owner::flush(m); gather(m, work); assert(work.len == 1 && work[0].request.key == 2); let active = work[0];
    owner::stage(m, 2); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.status == q::PENDING && m.published.v1 == 1 && m.published.v2 == 21);
    answer(m, active); assert(m.status == q::SUCCEEDED && m.published.v1 == 2 && m.published.v2 == 22 && m.published.v3 == 20);
    print("PASS inactive pending edits retain the active job and publish coherently");
    owner::stage(m, 1); owner::flush(m); gather(m, work); assert(work.len == 1); let obsolete = work[0];
    owner::stage(m, 0); owner::flush(m); gather(m, work); var cancelled = false; var selected = q::Work {}; var starts = 0;
    for item in work { if item.kind == q::START { selected = item; starts++; } else if item.kind == q::CANCEL || item.kind == q::CANCEL_SCOPE { cancelled = true; } }
    assert(cancelled && starts == 1 && selected.request.key == 22);
    assert(!owner::complete(m, obsolete.ticket, 200, "999")); answer(m, selected);
    assert(m.published.v0 == 0 && m.published.v1 == 3 && m.published.v2 == 22 && m.published.v3 == 2200);
    print("PASS branch switching retires selected work and rejects a late result");
    var restored = owner::restore(m.published); gather(restored, work); assert(work.len == 0);
    owner::stage(restored, 1); owner::flush(restored); gather(restored, work); assert(work.len == 0 && restored.published.v1 == 4 && restored.published.v3 == 2200);
    owner::stage(restored, 0); owner::flush(restored); gather(restored, work); assert(work.len == 1 && work[0].request.key == 4); answer(restored, work[0]); assert(restored.published.v3 == 40);
    print("PASS restored owners use current selected inputs without resume refetch");
    owner::stage(restored, 3); owner::flush(restored); gather(restored, work); assert(work.len == 1 && work[0].request.key == 4); answer(restored, work[0]); assert(restored.published.v3 == 40);
    print("PASS explicit refresh retries only the selected branch");
}
