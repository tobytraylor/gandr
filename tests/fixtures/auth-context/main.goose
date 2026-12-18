import std;
import auth_context_tasks from "../../../build/auth-context/generated";
import async_tasks from "../../../packages/runtime/tasks";
namespace q = async_tasks;
import async_tasks.async_values;
import async_tasks.async_frames;
namespace av = async_values;

fn drain<P>(m: P&, out: q::Work[>..]&) {
    out.clear(); loop { let w, ok = q::take_work(m.scope); if !ok { break; } if w.kind == q::START { out.push(w); } }
}
fn main() {
    var first = auth_context_tasks::begin_arguments(1, [3], 0, 1000, av::Store {}, 101);
    var second = auth_context_tasks::begin_arguments(1, [5], 0, 1000, av::Store {}, 202);
    var first_work: q::Work[>..] = []; var second_work: q::Work[>..] = [];
    drain(first, first_work); drain(second, second_work);
    assert(first.outcome.status == q::PENDING && second.outcome.status == q::PENDING);
    assert(first_work.len == 1 && second_work.len == 1);
    assert(auth_context_tasks::complete(second, second_work[0].ticket, 200, "5"));
    assert(second.outcome.status == q::SUCCEEDED && second.outcome.value == 207);
    assert(auth_context_tasks::complete(first, first_work[0].ticket, 200, "3"));
    assert(first.outcome.status == q::SUCCEEDED && first.outcome.value == 104);
    print("PASS generated RequestContext survives async suspension and reverse completion");
}
