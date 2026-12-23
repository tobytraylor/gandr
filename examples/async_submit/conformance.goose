import std;
import os;
import submit_async_model;
import submit_async_model_owner;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace owner = submit_async_model_owner;
namespace model = submit_async_model;
namespace q = async_tasks;
namespace av = async_values;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 0 && !m.has_view);
    assert(owner::complete(m, work[0].ticket, 200, "0"));
    assert(m.has_view && av::view(m.published.v0) == "" && av::view(m.published.v1) == "" && m.published.v2 == 0);
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::published(m); assert(owner::stage(m, 1, "Ada", true) != 0); owner::flush(m); gather(m, work);
    assert(work.len == 0 && av::view(m.published.v0) == "Ada" && av::view(m.published.v1) == "");
    print("PASS editing the query commits local text without starting a submitted read");
    owner::published(m); assert(owner::stage(m, 0) != 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 3 && av::view(m.published.v1) == "");
    assert(owner::complete(m, work[0].ticket, 200, "3"));
    assert(av::view(m.published.v1) == "Ada" && m.published.v2 == 3);
    print("PASS submit stages the committed query and publishes its matching async result");
    var resumed = owner::restore(m.published); gather(resumed, work);
    assert(work.len == 0 && av::view(resumed.published.v1) == "Ada" && resumed.published.v2 == 3);
    print("PASS completed form state resumes without refetch");
    owner::dispose(m); owner::dispose(resumed);
}
