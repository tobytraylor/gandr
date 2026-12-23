import std;
import os;
import focus_model;
import focus_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = focus_model; namespace owner = focus_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 7); assert(owner::complete(m, work[0].ticket, 200, "7"));
    assert(m.has_view && m.published.v0 == 0 && m.published.v1 == 7);
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::published(m); owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(m.published.v0 == 1 && work.len == 0); print("PASS async component focus stages local state without refetching settings");
    owner::published(m); owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(m.published.v0 == 0 && work.len == 0); print("PASS blur stages the same local state through the async owner");
    owner::published(m); owner::stage(m, 2); owner::flush(m); gather(m, work);
    assert(work.len == 1); let ticket = work[0].ticket;
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 0);
    assert(owner::complete(m, ticket, 200, "8")); assert(m.published.v0 == 1 && m.published.v1 == 8);
    print("PASS focus changes retain unrelated pending work and publish with its result");
    owner::dispose(m); assert(owner::stage(m, 1) == 0);
    print("PASS disposed async owners ignore later focus events");
}
