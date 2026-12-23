import std;
import os;
import legacy_model;
import legacy_model_owner;
import async_tasks from "__TASKS__";
namespace model = legacy_model; namespace owner = legacy_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 4 && m.has_view && m.published.loading_content == 0);
    answer(m, work[0]); answer(m, work[1]); assert(m.published.loading_content == 1 && !model::valid(m.published));
    answer(m, work[2]); answer(m, work[3]); assert(model::valid(m.published) && m.published.loading_content == 3);
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    assert(!owner::dispose_child(m, owner::child(m, 1)));
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 4 && m.published.v0 == 3 && m.published.loading_content == 3);
    for w in work { answer(m, w); } assert(m.published.v0 == 4 && m.published.v1 == 18 && m.published.v2 == 58 && model::valid(m.published));
    owner::dispose(m); print("PASS standalone non-Show boundaries reveal independently, guard lifetime interop and retain coherent refresh");
}
