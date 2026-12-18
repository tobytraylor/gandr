import std;
import nested_depth;
import nested_depth_owner;
import async_tasks from "__TASKS__";
namespace model = nested_depth; namespace owner = nested_depth_owner; namespace q = async_tasks;
fn answer(m: owner::Owner&, w: q::Work) { var text: u8[>..] = []; format(text, w.request.key); assert(owner::complete(m, w.ticket, 200, text)); }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = [];
    loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } }
    assert(work.len == 6 && m.published.loading_content == 1 && model::loading_ranges(m.published) == 11);
    var text: u8[>..] = []; model::html(text, m.published); assert(find(text, "Outer must not flash") < 0 && find(text, "Middle waiting") >= 0 && find(text, "Inner waiting") < 0);
    print("PASS three-level nesting with a zero-field outer wrapper exposes the nearest pending fallback immediately");
    answer(m, work[2]); answer(m, work[3]); assert(m.published.loading_content == 5 && !owner::visible(m, 3) && model::loading_ranges(m.published) == 11);
    answer(m, work[4]); answer(m, work[5]); assert(m.published.loading_content == 13 && owner::visible(m, 5) && !owner::visible(m, 4));
    print("PASS hidden deep completion does not delay a disjoint sibling boundary");
    answer(m, work[0]); answer(m, work[1]); assert(m.published.loading_content == 15 && model::valid(m.published) && model::loading_ranges(m.published) == 15);
    assert(owner::visible(m, 3) && owner::visible(m, 4)); text.clear(); model::html(text, m.published); assert(find(text, "After nested: ") >= 0 && find(text, "waiting") < 0);
    owner::dispose(m); print("PASS leaving nested lowering restores the parent scope for following components and a separate sibling");
}
