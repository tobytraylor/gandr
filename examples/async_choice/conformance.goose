import std;
import async_choice_model;
import async_choice_model_owner;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace model = async_choice_model;
namespace owner = async_choice_model_owner;
namespace q = async_tasks;
namespace av = async_values;

fn main() {
    var m = owner::begin();
    assert(!m.has_view);
    var work: q::Work[>..] = [];
    loop {
        let item, ok = owner::take_work(m);
        if !ok { break; }
        if item.kind == q::START { work.push(item); }
    }
    assert(work.len == 1);
    assert(owner::complete(m, work[0].ticket, 200, "5"));
    assert(m.has_view && m.status == q::SUCCEEDED);
    assert(av::view(m.published.v0) == "basic");
    assert(av::view(m.published.v1) == "basic");
    var html: u8[>..] = []; model::html(html, m.published);
    assert(find(html, "data-gs-component-generation=\"0\"") >= 0);
    print("PASS async choice initial signal completes");

    owner::published(m);
    assert(owner::stage(m, 0, "pro", true) != 0);
    owner::flush(m);
    loop {
        let item, ok = owner::take_work(m);
        if !ok { break; }
        if item.kind == q::START { assert(owner::complete(m, item.ticket, 200, "3")); }
    }
    assert(av::view(m.published.v0) == "pro");
    print("PASS select value-change stages and publishes string choice");
}
