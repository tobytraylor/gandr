import std;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
fn check(value: bool, label: const u8[:]) { assert(value); print("PASS ", label); }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn html(m: const owner::Owner&) -> u8[>..] { var out: u8[>..] = []; model::html(out, m.published); return out; }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = [];
    loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
    check(work.len == 4 && m.published.loading_content == 0, "nested child work starts eagerly while together holds a synchronous peer");
    answer(m, work[0]); answer(m, work[1]);
    check(m.published.loading_content == 5 && model::renderable(m.published) && !model::valid(m.published), "together releases minimally ready direct slots without waiting for nested Loading");
    let body = html(m); check(find(body, "Inner waiting") >= 0 && find(body, "Static content") >= 0 && find(body, "Outer waiting") < 0 && find(body, "Static waiting") < 0, "a released direct slot may still contain an independent nested fallback");
    answer(m, work[2]); answer(m, work[3]);
    check(m.published.loading_content == 7 && model::valid(m.published), "nested Loading completes under the released group"); owner::dispose(m);
}
