import std;
import os;
import keyboard_async_model;
import keyboard_async_model_owner;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace owner = keyboard_async_model_owner;
namespace model = keyboard_async_model;
namespace q = async_tasks;
namespace av = async_values;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 0 && !m.has_view);
    assert(owner::complete(m, work[0].ticket, 200, "0"));
    assert(m.has_view && av::view(m.published.v0) == "" && m.published.v1 == 0);
    print("PASS completed initial keyboard state is ready for no-refetch resumption");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::published(m); assert(owner::stage(m, 0, "Enter", true) != 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 5 && av::view(m.published.v0) == "");
    assert(owner::complete(m, work[0].ticket, 200, "5"));
    assert(av::view(m.published.v0) == "Enter" && m.published.v1 == 5);
    print("PASS named key text starts its dependent async request and publishes coherently");
    owner::published(m); assert(owner::stage(m, 0, "🦢", true) != 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 4);
    assert(owner::complete(m, work[0].ticket, 200, "4"));
    var resumed = owner::restore(m.published); gather(resumed, work);
    assert(work.len == 0 && av::view(resumed.published.v0) == "🦢" && resumed.published.v1 == 4);
    print("PASS UTF-8 key bytes remain owned and the replacement resumes without refetch");
    owner::dispose(m); owner::dispose(resumed);
}
