import std;
import os;
import text_helper_model;
import text_helper_model_owner;
import text_helper_model_tasks;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace owner = text_helper_model_owner;
namespace model = text_helper_model;
namespace tasks = text_helper_model_tasks;
namespace av = async_values;
namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 1 && !m.has_view);
    assert(owner::complete(m, work[0].ticket, 200, "1"));
    assert(m.has_view && av::view(m.published.v1) == "Ada" && av::view(m.published.v2) == "Ada");
    print("PASS text helpers compose after an async argument is ready and derive component text");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    if argv.len > 2 { var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::published(m); owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 0 && av::view(m.published.v2) == "Ada");
    assert(owner::complete(m, work[0].ticket, 200, "0"));
    assert(av::view(m.published.v1) == "Guest" && av::view(m.published.v2) == "Guest");
    print("PASS changed async input publishes owned helper text without replacing the held view early");
    var resumed = owner::restore(m.published); gather(resumed, work);
    assert(resumed.has_view && work.len == 0 && av::view(resumed.published.v2) == "Guest");
    var unicode = av::text("é🦢"); let copied = tasks::sync_2(unicode);
    unicode.bytes[0] = 255;
    assert(av::view(copied) == "é🦢");
    print("PASS completed state resumes without refetch and helper results preserve UTF-8 bytes");
    owner::dispose(m); owner::dispose(resumed);
}
