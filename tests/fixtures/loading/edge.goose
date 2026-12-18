import std;
import loading_edge;
import loading_edge_owner;
import async_tasks from "__TASKS__";
namespace model = loading_edge; namespace owner = loading_edge_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 3 && m.has_view && m.published.loading_content == 12);
    var text: u8[>..] = []; model::html(text, m.published); assert(find(text, "Never visible") < 0 && find(text, "Never waiting sync") < 0 && find(text, "Immediate empty child") >= 0);
    print("PASS synchronous and zero-field children are ready inline without fallback flashes");
    assert(work[0].request.key == 3); owner::published(m); answer(m, work[0]);
    assert(m.published.loading_content == 13 && m.published.v2 == 0 && (owner::published(m) & (1 as u64) << 63) != 0);
    text.clear(); model::html(text, m.published); assert(find(text, "Waiting zero") < 0 && find(text, "Waiting pair") >= 0);
    print("PASS eager sibling work overlaps and a zero-valued first result still publishes its own boundary");
    answer(m, work[1]); answer(m, work[2]); assert(model::valid(m.published) && m.published.loading_content == 15);
    let old = owner::child(m, 4); owner::stage(m, 0); owner::flush(m); gather(m, work);
    assert(m.published.loading_content == 7 && !owner::visible(m, 4)); owner::stage(m, 1); owner::flush(m); gather(m, work);
    assert(work.len == 0 && m.published.loading_content == 15 && owner::child(m, 4).generation > old.generation && model::valid(m.published));
    print("PASS zero-field conditional boundaries reset and reveal synchronously on a fresh lifetime");
    owner::stage(m, 2); owner::flush(m); gather(m, work); assert(work.len == 3 && m.published.v0 == 3 && m.published.loading_content == 15);
    for w in work { answer(m, w); } assert(m.published.v0 == 4 && m.published.v4 == 3 && model::valid(m.published));
    print("PASS shared changes retain all ready boundaries and independent seeded state remains intact");
    owner::dispose(m);
}
