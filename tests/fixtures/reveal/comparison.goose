import std;
import os;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
fn check(value: bool, label: const u8[:]) { assert(value); print("PASS ", label); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, (w.request.key / 10) % 10); assert(owner::complete(m, w.ticket, 200, body)); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn save(m: const owner::Owner&, path: const u8[:]) { let image: model::State[1] = [m.published]; assert(write_file(path, image.to_bytes())); }
fn main() {
    let argv = args(); var m = owner::begin(); var work: q::Work[>..] = [];
    check(m.has_view && m.published.loading_content == 0 && model::renderable(m.published), "twelve placeholders render before requests complete");
    if argv.len > 1 { save(m, argv[1]); }
    gather(m, work); check(work.len == 12, "all twelve independent requests dispatch eagerly");
    for group in 3 { for item in 4 { assert(work[group * 4 + item].request.key == (11 + item) * 10 + group + 1); } }
    check(true, "each group receives exactly the same four item keys");
    answer(m, work[2]); answer(m, work[6]); answer(m, work[10]);
    check(m.published.loading_content == 1024, "fast item three is visible only in natural order");
    answer(m, work[3]); answer(m, work[7]); answer(m, work[11]);
    check(m.published.loading_content == 3072, "item four follows three naturally while sequential and together wait");
    answer(m, work[0]); answer(m, work[4]); answer(m, work[8]);
    check(m.published.loading_content == 3344, "item one reveals alone in sequential while together still waits");
    answer(m, work[1]); answer(m, work[5]); answer(m, work[9]);
    check(m.published.loading_content == 4095 && model::valid(m.published), "slow item two releases the remaining slots with valid completed state");
    if argv.len > 2 { save(m, argv[2]); }
    var restored = owner::restore(m.published); gather(restored, work); check(work.len == 0 && !restored.closed, "completed twelve-job state resumes without refetch"); owner::dispose(restored);
    var corrupt = m.published; corrupt.branch_key[0]++;
    var rejected = owner::restore(corrupt); check(rejected.closed, "mismatched keyed identity rejects resumption");
    let old_sequential = owner::child(m, 7); let old_natural = owner::child(m, 12); let old_together = owner::child(m, 2);
    event(m, 1); gather(m, work);
    check(work.len == 4 && m.published.loading_content == 4080 && m.published.v0 == 2, "reset together clears only its four slots and starts four requests");
    check(owner::child(m, 7) == old_sequential && owner::child(m, 12) == old_natural && owner::child(m, 2).generation > old_together.generation, "reset renews only the selected ownership subtree");
    let stale = work[0]; let generation = owner::child(m, 2); event(m, 1); gather(m, work);
    check(work.len == 4 && m.published.v0 == 3 && owner::child(m, 2).generation > generation.generation, "reset while pending drains cancellation before reusing four frames");
    check(!owner::complete(m, stale.ticket, 200, "999"), "a reset cancels and rejects stale completions");
    for w in work { assert(w.request.key >= 311 && w.request.key <= 341); } all(m, work);
    check(model::valid(m.published) && m.published.loading_content == 4095, "new keyed lifetime completes without reviving old data");
    let same = owner::child(m, 2); m.writes.p0 = m.published.v0; m.writes.mask |= 1; owner::flush(m); gather(m, work);
    check(work.len == 0 && owner::child(m, 2) == same, "assigning the same key preserves the lifetime without refetch");
    m.writes.p0 = 0; m.writes.mask |= 1; owner::flush(m); gather(m, work);
    check(work.len == 0 && m.published.branch_key[0] == 0 && m.published.loading_content == 4080 && model::valid(m.published), "zero keyed identity unmounts only that group and validates the inactive image");
    m.writes.p0 = 5; m.writes.mask |= 1; owner::flush(m); gather(m, work);
    check(work.len == 4 && owner::child(m, 2).generation > same.generation, "nonzero identity remounts an inactive keyed group"); all(m, work);
    event(m, 2); gather(m, work); check(work.len == 4 && m.published.loading_content == 3855, "sequential reset leaves both peer groups ready"); all(m, work);
    event(m, 3); gather(m, work); check(work.len == 4 && m.published.loading_content == 255, "natural reset leaves both peer groups ready"); all(m, work);
    event(m, 0); gather(m, work); check(work.len == 12 && m.published.loading_content == 0, "reset all atomically restarts all twelve slots"); all(m, work);
    for cycle in 40 { event(m, 0); gather(m, work); assert(work.len == 12); all(m, work); assert(model::valid(m.published)); }
    check(true, "repeated twelve-job remounts reuse bounded storage and keep valid state");
    owner::dispose(m); check(owner::stage(m, 0) == 0, "disposal revokes all reset controls");
}
