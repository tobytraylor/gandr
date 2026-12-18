import std;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
fn main() {
    var m = owner::begin(); assert(m.published.loading_content == 1 && model::renderable(m.published));
    var html: u8[>..] = []; model::html(html, m.published);
    assert(find(html, "Immediate content") >= 0 && find(html, "First fallback") < 0 && find(html, "Frontier fallback") >= 0 && find(html, "Tail fallback") < 0);
    print("PASS synchronous prefix renders inline while only the pending frontier has a fallback");
    var count = 0; loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); count++; } }
    assert(count == 2 && m.published.loading_content == 7 && model::valid(m.published));
    print("PASS zero-field slots release in order without extra async work or phantom barriers"); owner::dispose(m);
}
