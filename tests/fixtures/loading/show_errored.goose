import std;
import show_errored_model;
import show_errored_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = show_errored_model; namespace owner = show_errored_model_owner; namespace q = async_tasks;

fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear();
    loop { let item, ok = owner::take_work(m); if !ok { break; } if item.kind == q::START { work.push(item); } }
}

fn main() {
    var m = owner::begin(); var work: q::Work[>..] = [];
    gather(m, work); assert(work.len == 0 && model::well_formed(m.published));
    owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 2 && m.published.branches == 0 && m.published.error_visible == 0);
    let stale = work[0].ticket;
    assert(owner::complete(m, stale, 500, "private failure"));
    gather(m, work);
    assert(m.published.error_visible == 1 && m.published.branches == 1);
    assert(owner::event_component(m, 0, m.published.error_generation) != 0); owner::flush(m); gather(m, work);
    owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(m.published.branches == 0 && work.len == 0 && model::valid(m.published));
    var hidden_html:u8[>..]=[]; model::html(hidden_html,m.published);
    assert(find(hidden_html,"role=\"alert\"")<0 && find(hidden_html,"Panel result")<0);
    assert(!owner::complete(m, stale, 200, "stale"));
    owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 2 && m.published.error_visible == 0);
    var pending_html:u8[>..]=[]; model::html(pending_html,m.published);
    assert(find(pending_html,"role=\"alert\"")<0 && find(pending_html,"Panel result")<0);
    for item in work { assert(owner::complete(m, item.ticket, 200, "4")); }
    assert(model::valid(m.published) && m.published.branches == 1 && m.published.error_visible == 0);
    print("PASS Show membership inside Errored routes failure through the active branch");
}
