import std;
import show_reveal_model;
import show_reveal_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = show_reveal_model; namespace owner = show_reveal_model_owner; namespace q = async_tasks;

fn gather(m: owner::Owner&, work: q::Work[>..]&) {
    work.clear();
    loop { let item, ok = owner::take_work(m); if !ok { break; } if item.kind == q::START { work.push(item); } }
}
fn answer(m: owner::Owner&, item: q::Work) {
    var body: u8[>..] = []; format(body, item.request.key);
    assert(owner::complete(m, item.ticket, 200, body));
}
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = [];
    gather(m, work); assert(work.len == 2 && model::well_formed(m.published));
    for item in work { answer(m, item); }
    assert(model::valid(m.published) && m.published.loading_content == 3);
    owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 2 && m.published.branches == 0 && m.published.loading_content == 3);
    var pending_html: u8[>..] = []; model::html(pending_html, m.published);
    assert(find(pending_html, "Panel result: 0") < 0 && find(pending_html, "Waiting for sibling") < 0);
    let stale = work[0].ticket;
    owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(work.len == 0 && !owner::complete(m, stale, 200, "stale"));
    owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 2 && m.published.branches == 0);
    for item in work { answer(m, item); }
    assert(model::valid(m.published) && m.published.branches == 1 && m.published.loading_content == 3);
    print("PASS direct Show Reveal slot retains sibling ordering and empty remount");
}
