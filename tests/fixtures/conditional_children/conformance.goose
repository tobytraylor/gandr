import std;
import conditional_edge;
import conditional_edge_owner;
import async_tasks from "../../../packages/runtime/tasks";
namespace model = conditional_edge; namespace owner = conditional_edge_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn all(m: owner::Owner&, work: q::Work[>..]&) { for w in work { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); } }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 2); all(m, work); assert(m.published.enabled == 15 && model::valid(m.published));
    print("PASS a false branch does not evaluate an otherwise trapping child initializer");
    owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 2); all(m, work); assert(m.published.v1 == 1);
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 2); let first = work[0]; let second = work[1]; assert(m.current.v4 == 7);
    owner::stage(m, 3); owner::flush(m); var other: q::Work[>..] = []; gather(m, other); assert(other.len == 0 && m.current.v4 == 7 && m.published.branches == 2);
    var body: u8[>..] = []; format(body, first.request.key); assert(owner::complete(m, first.ticket, 200, body)); body.clear(); format(body, second.request.key); assert(owner::complete(m, second.ticket, 200, body));
    assert(m.published.branches == 3 && m.published.v4 == 7 && m.published.v5 == 100 && m.published.v6 == 34 && model::valid(m.published));
    print("PASS nonzero child seeds survive unrelated publication during a pending first mount");
    assert(m.children.nodes[2].parent == 1); let old = owner::child(m, 2); owner::stage(m, 1); owner::flush(m); gather(m, work); assert(work.len == 0 && m.published.branches == 2);
    assert(owner::child(m, 1).slot < 0 && owner::child(m, 2).slot < 0 && owner::child(m, 3).slot == 3 && owner::stage_scoped(m, 99, old) == 0);
    print("PASS conditional retirement cascades through static descendants while a zero-field sibling branch survives");
    m.children.nodes[1].generation = q::MAX; m.children.nodes[2].generation = q::MAX; m.current.branch_generation[0] = q::MAX; m.published.branch_generation[0] = q::MAX;
    owner::stage(m, 0); owner::flush(m); gather(m, work); assert(work.len == 0 && m.status == q::FAILED && m.error.kind == q::CAPACITY && m.published.branches == 2);
    owner::dispose(m); print("PASS exhausted branch generations fail without wrapping or publishing a partial mount");
}
