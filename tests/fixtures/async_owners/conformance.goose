import std;
import nested_owner_model;
import nested_owner_model_owner;
import async_tasks from "../../../packages/runtime/tasks";
import async_tasks.async_values;
namespace model = nested_owner_model; namespace owner = nested_owner_model_owner; namespace q = async_tasks; namespace av = async_values;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 3);
    for w in work { assert(owner::complete(m, w.ticket, 200, "2")); }
    assert(m.has_view && model::valid(m.published));
    assert(av::view(m.published.v1.name) == "東京" && m.published.v1.active == 1 && av::view(m.published.v2) == "ready 🦆");
    assert(m.children.nodes[2].parent == 1 && m.children.nodes[3].parent == 0);
    print("PASS nested static parentage and owned Unicode record/string results survive program retirement");
    assert(owner::dispose_child(m, owner::child(m, 1))); assert(owner::child(m, 2).slot < 0 && owner::child(m, 3).slot == 3);
    owner::stage(m, 0);
    // Projecting newer queued source state must not evaluate the retired division by zero.
    let projected = model::project(m.published, m.writes); assert(projected.v0 == 1 && projected.v3 == 100);
    owner::flush(m); gather(m, work); assert(work.len == 1); assert(owner::complete(m, work[0].ticket, 200, "1"));
    assert(m.status == q::SUCCEEDED && m.published.v0 == 1 && m.published.v3 == 100 && av::view(m.published.v4) == "ready 🦆");
    owner::dispose(m); print("PASS retiring an ancestor stops descendant computation while queued parent reads and sibling updates remain valid");
}
