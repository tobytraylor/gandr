import std;
import os;
import constant_model;
import constant_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace owner = constant_model_owner;
namespace model = constant_model;
namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 7 && !m.has_view);
    assert(owner::complete(m, work[0].ticket, 200, "7"));
    assert(m.has_view && m.published.v0 == 0 && m.published.v1 == 7);
    print("PASS constant scalar and boolean arguments start without a dummy source signal");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::published(m); owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.published.v0 == 1 && m.published.v1 == 7);
    print("PASS unrelated source updates retain the constant async result without refetch");
    owner::published(m); owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 7 && m.published.v1 == 7);
    assert(owner::complete(m, work[0].ticket, 200, "8")); assert(m.published.v1 == 8);
    print("PASS explicit refresh repeats the same arguments and publishes the replacement");
    owner::published(m); owner::flush(m); gather(m, work); assert(work.len == 0);
    var resumed = owner::restore(m.published); gather(resumed, work);
    assert(work.len == 0 && resumed.has_view && resumed.published.v1 == 8);
    print("PASS completed state resumes without refetch and unchanged flush does not restart");
    owner::dispose(m); owner::dispose(resumed);
}
