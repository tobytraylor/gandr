import std;
import repeated_model;
import async_tasks from "__TASKS__";
namespace q = async_tasks;
fn main() {
    var m = repeated_model::begin(10); var work: q::Work[>..] = [];
    loop { let w, ok = q::take_work(m.scope); if !ok { break; } if w.kind == q::START { work.push(w); } }
    assert(work.len == 2);
    for w in work { var body: u8[>..] = []; format(body, w.request.key + 100); assert(repeated_model::complete(m, w.ticket, 200, body)); }
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 221);
    print("PASS concurrent calls to the same async helper preserve both results");
}
