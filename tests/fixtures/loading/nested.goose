import std;
import os;
import nested_loading_model;
import nested_loading_model_owner;
import async_tasks from "__TASKS__";
namespace model = nested_loading_model; namespace owner = nested_loading_model_owner; namespace q = async_tasks;
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn html(m: const owner::Owner&) -> u8[>..] { var text: u8[>..] = []; model::html(text, m.published); return text; }
fn main() {
    var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); assert(work.len == 0 && model::valid(m.published));
    event(m, 1); gather(m, work); assert(work.len == 4 && m.published.loading_content == 0);
    assert(find(html(m), "Waiting for outer") >= 0 && find(html(m), "Waiting for inner") < 0 && model::loading_ranges(m.published) == 1);
    print("PASS nested work starts eagerly while only the outer fallback range exists");
    let generation = owner::child(m, 3).generation;
    answer(m, work[0]); answer(m, work[1]);
    assert(m.published.loading_content == 1 && m.published.v3 == 14 && model::loading_ranges(m.published) == 3);
    assert(find(html(m), "Waiting for outer") < 0 && find(html(m), "Waiting for inner") >= 0 && owner::visible(m, 2) && !owner::visible(m, 3));
    assert(owner::stage(m, 0) == 0);
    print("PASS outer first readiness excludes nested fields and places the inner fallback");
    event(m, 4); assert(m.published.v2 == 1); answer(m, work[2]); answer(m, work[3]);
    assert(m.published.loading_content == 3 && m.published.v5 == 54 && owner::visible(m, 3) && model::valid(m.published));
    assert(owner::child(m, 3).generation == generation && find(html(m), "Waiting for inner") < 0);
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); }
    print("PASS inner settlement preserves its existing owner while shell progress remains independent");
    event(m, 3); gather(m, work); assert(work.len == 4 && m.published.v1 == 3 && m.published.loading_content == 3);
    answer(m, work[2]); answer(m, work[3]); assert(m.published.v1 == 3 && m.published.v3 == 14 && m.published.v5 == 54);
    answer(m, work[0]); answer(m, work[1]); assert(m.published.v1 == 4 && m.published.v3 == 18 && m.published.v5 == 58 && model::valid(m.published));
    print("PASS shared refresh keeps both ready nested contents coherent instead of returning to fallbacks");
    event(m, 2); gather(m, work); event(m, 1); gather(m, work); assert(work.len == 4);
    answer(m, work[2]); answer(m, work[3]);
    assert(m.published.loading_content == 2 && !owner::visible(m, 3) && !owner::visible(m, 2) && model::loading_ranges(m.published) == 1);
    assert(find(html(m), "Waiting for outer") >= 0 && find(html(m), "Inner result") < 0 && owner::stage(m, 0) == 0);
    print("PASS an inner result can settle behind an unfinished ancestor without exposing DOM or events");
    answer(m, work[0]); answer(m, work[1]);
    assert(m.published.loading_content == 3 && owner::visible(m, 3) && find(html(m), "Waiting for inner") < 0);
    print("PASS revealing an ancestor includes already-ready inner content directly");
    event(m, 2); gather(m, work); event(m, 1); gather(m, work); let stale = work[0]; let old = owner::child(m, 3);
    event(m, 2); gather(m, work); assert(m.published.loading_content == 0 && model::loading_ranges(m.published) == 0 && !owner::complete(m, stale.ticket, 200, "999"));
    event(m, 1); gather(m, work); assert(work.len == 4 && owner::child(m, 3).generation > old.generation && m.current.v4 == 0);
    for w in work { answer(m, w); } assert(model::valid(m.published));
    assert(owner::stage_scoped(m, 0, old) == 0);
    print("PASS ancestor disposal cancels both scopes and remount renews nested generations");
    event(m, 0); gather(m, work); assert(work.len == 2 && m.published.v4 == 0 && m.published.v5 == 58); for w in work { answer(m, w); }
    assert(m.published.v4 == 1 && m.published.v5 == 62 && m.published.v3 == 18);
    print("PASS nested local refresh leaves the outer result and owner intact");
    event(m, 2); gather(m, work); event(m, 1); gather(m, work); owner::stage(m, 3); for w in work { answer(m, w); }
    assert(m.published.loading_content == 0); owner::flush(m); gather(m, work); assert(work.len == 4); for w in work { answer(m, w); }
    assert(m.published.v1 == 5 && m.published.loading_content == 3 && m.published.v3 == 22 && m.published.v5 == 62);
    print("PASS newer queued inputs prevent stale first reveals in both nested scopes");
    var bad = m.published; bad.loading_content = 4; assert(!model::renderable(bad)); bad = m.published; bad.ready &= ~32; assert(!model::renderable(bad));
    owner::dispose(m); print("PASS nested image validation rejects unknown flags and incomplete revealed content");
}
