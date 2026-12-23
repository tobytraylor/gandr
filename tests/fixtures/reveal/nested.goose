import std;
import os;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
const FIRST: u64[4] = __FIRST__; const SECOND: u64[4] = __SECOND__; const LEGAL: u64 = __LEGAL__; const FALLBACK: u64 = __FALLBACK__;
fn check(value: bool, label: const u8[:]) { assert(value); print("PASS ", label); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn slot(m: owner::Owner&, work: const q::Work[:], i: i64) { answer(m, work[i * 2]); answer(m, work[i * 2 + 1]); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn save(m: const owner::Owner&, path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn main() {
    let argv = args(); var m = owner::begin(); var work: q::Work[>..] = [];
    check(m.has_view && model::renderable(m.published) && !model::valid(m.published), "nested pending shell renders but cannot resume");
    if argv.len > 1 { save(m, argv[1]); }
    check(model::loading_fallbacks(m.published) == FALLBACK, "collapsed ancestor and local fallback frontiers compose");
    gather(m, work); check(work.len == 8, "all four slots dispatch both requests before outer or inner release");
    let first: i64[4] = [2, 3, 0, 1];
    for index, i in first { slot(m, work, index); assert(m.published.loading_content == FIRST[i]); }
    check(model::valid(m.published), "fast later inner completion obeys the complete outer/inner policy matrix");
    if argv.len > 2 { save(m, argv[2]); }
    for mask in 16 { var image = m.published; image.loading_content = mask as u64; assert(model::renderable(image) == ((LEGAL & ((1 as u64) << mask)) != 0)); }
    check(true, "snapshot validation rejects forbidden composite visibility masks");
    let before = owner::child(m, 2); event(m, 4); gather(m, work);
    check(work.len == 8 && m.published.loading_content == 0 && owner::child(m, 2).generation > before.generation, "keyed group reset clears outer and inner release without serializing requests");
    let second: i64[4] = [1, 0, 3, 2];
    for index, i in second { slot(m, work, index); assert(m.published.loading_content == SECOND[i]); }
    check(model::valid(m.published), "minimal inner readiness releases together while sequential waits for full composite completion");
    event(m, 4); gather(m, work); let stale = work[0]; event(m, 4); var fresh: q::Work[>..] = []; gather(m, fresh);
    check(fresh.len == 8 && !owner::complete(m, stale.ticket, 200, "999"), "nested reset drains cancelled frames and rejects stale completions"); all(m, fresh);
    event(m, 0); gather(m, work); check(work.len == 2 && m.published.loading_content == 15 && m.published.v2 == 0, "ready nested refresh retains content and local state until replacement commits"); all(m, work);
    check(m.published.v2 == 1 && model::valid(m.published), "nested refresh publishes coherent local state");
    event(m, 4); gather(m, work); event(m, 5); check(m.published.v1 == 1, "unrelated shell updates while the nested tree waits"); all(m, work);
    var resumed = owner::restore(m.published); gather(resumed, work); check(work.len == 0 && !resumed.closed, "completed nested image resumes without dispatch"); owner::dispose(resumed);
    owner::dispose(m); check(owner::stage(m, 4) == 0, "root disposal revokes all nested control authority");
}
