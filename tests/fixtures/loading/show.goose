import std;
import os;
import show_loading_model;
import show_loading_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = show_loading_model; namespace owner = show_loading_model_owner; namespace q = async_tasks;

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
    gather(m, work); assert(work.len == 0 && model::valid(m.published) && m.published.branches == 0 && m.published.loading_content == 1);
    let initial = m.published;
    let argv = args();
    if argv.len > 3 {
        let initial_image: model::State[1] = [initial];
        var initial_html: u8[>..] = []; model::html(initial_html, initial);
        assert(write_file(argv[2], initial_image.to_bytes())); assert(write_file(argv[3], initial_html));
    }
    assert(owner::stage(m, 1) != 0); owner::flush(m); gather(m, work);
    assert(work.len == 2 && m.published.branches == 0 && m.published.loading_content == 1);
    var pending_html: u8[>..] = []; model::html(pending_html, m.published);
    assert(find(pending_html, "Waiting for panel") < 0 && find(pending_html, "Panel result") < 0);
    let stale = work[0].ticket;
    owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(m.published.branches == 0 && m.published.loading_content == 1 && work.len == 0);
    assert(!owner::complete(m, stale, 200, "stale"));
    owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(m.published.branches == 0 && work.len == 2);
    var remount_html: u8[>..] = []; model::html(remount_html, m.published);
    assert(find(remount_html, "Waiting for panel") < 0 && find(remount_html, "Panel result") < 0);
    for item in work { answer(m, item); }
    assert(model::valid(m.published) && m.published.loading_content == 1);
    if argv.len > 1 { let image: model::State[1] = [m.published]; var final_html: u8[>..] = []; model::html(final_html, m.published); assert(write_file(argv[1], image.to_bytes())); if argv.len > 4 { assert(write_file(argv[4], final_html)); } }
    print("PASS Show membership inside Loading cancels, remounts and preserves boundary readiness");
}
