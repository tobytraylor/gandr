import std;
import async_checkbox_model;
import async_checkbox_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = async_checkbox_model; namespace owner = async_checkbox_model_owner; namespace q = async_tasks;

fn gather(m: owner::Owner&, out: q::Work[>..]&) {
    out.clear(); loop { let work, ok = owner::take_work(m); if !ok { break; } if work.kind == q::START { out.push(work); } }
}
fn answer(m: owner::Owner&, work: q::Work, value: const u8[:]) { assert(owner::complete(m, work.ticket, 200, value)); }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 1);
    answer(m, work[0], "1"); assert(m.status == q::SUCCEEDED && m.has_view && m.published.v0 == 1 && m.published.v1 == 1);
    print("PASS async checkbox initial bool source dispatches and publishes its result");
    assert(owner::stage(m, 0, [], false, 0) == 0 || m.writes.mask != 0); owner::flush(m); gather(m, work); assert(work.len == 1);
    answer(m, work[0], "0"); assert(m.status == q::SUCCEEDED && m.published.v0 == 0 && m.published.v1 == 0);
    print("PASS checked zero stages a new async read and publishes source/result coherently");
    assert(owner::stage(m, 0, [], false, 2) == 0); assert(m.writes.mask == 0);
    print("PASS noncanonical checked payloads are rejected before staging");
    assert(owner::stage(m, 0, [], false, 1) == 0 || m.writes.mask != 0); owner::flush(m); gather(m, work); assert(work.len == 1);
    answer(m, work[0], "1"); assert(m.status == q::SUCCEEDED && m.published.v0 == 1 && m.published.v1 == 1);
    print("PASS checked one restores the async source and result");
}
