import std;
import os;
import __MODEL__;
import __MODEL___owner;
import async_tasks from "__TASKS__";
namespace model = __MODEL__; namespace owner = __MODEL___owner; namespace q = async_tasks;
const ORDER: i32 = __ORDER__; const ERROR_SLOT: i32 = __SLOT__;
fn check(v: bool, s: const u8[:]) { assert(v); print("PASS ", s); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, status, body)); }
fn pair(m: owner::Owner&, work: const q::Work[:], slot: i64) { answer(m, work[slot * 2]); answer(m, work[slot * 2 + 1]); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn save(m: const owner::Owner&, path: const u8[:]) { let s: model::State[1] = [m.published]; assert(write_file(path, s.to_bytes())); }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn main() { let argv = args(); var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    check(work.len == 4 && m.published.loading_content == 0, "Reveal starts guarded and sibling work before either slot is ready"); if argv.len > 1 { save(m, argv[1]); }
    answer(m, work[ERROR_SLOT * 2], 500); let visible = ORDER == 3 || (ORDER == 1 && ERROR_SLOT == 0); let flag = (1 as u64) << ERROR_SLOT;
    check(m.published.error_visible == 1 && m.published.loading_content == (if visible { flag } else { 0 }), "handled error becomes ready output subject to the outer policy");
    check(model::error_range_active(m.published) == visible, "range materialization follows outer reveal permission");
    if !visible { let epoch = m.published.error_generation; check(owner::event_component(m, 0, epoch) == 0 && m.writes.reset_error == 0, "hidden error fallback cannot receive a reset event"); } else { check(m.writes.reset_error == 0, "visible fallback does not start a retry automatically"); }
    pair(m, work, 1 - ERROR_SLOT); check(m.published.loading_content == 3 && model::valid(m.published), "sibling readiness releases the complete safe error view"); if argv.len > 3 { save(m, argv[3]); }
    var resumed = owner::restore(m.published); var none: q::Work[>..] = []; gather(resumed, none); check(none.len == 0 && !resumed.closed, "completed Reveal error image resumes without I/O"); owner::dispose(resumed);
    event(m, 0); gather(m, work); check(work.len == 2 && m.published.error_visible == 1 && m.published.loading_content == 3, "retry retains released error output without resetting Reveal order"); all(m, work); check(m.published.error_visible == 0 && model::valid(m.published), "successful retry replaces only the guarded output"); if argv.len > 2 { save(m, argv[2]); }
    event(m, 1); gather(m, work); check(work.len == 2 && m.published.loading_content == 3 && m.published.error_visible == 0, "ready refresh does not reapply initial Reveal gating"); answer(m, work[0], 500); let generation = m.published.error_generation; check(m.published.error_visible == 1 && m.published.loading_content == 3, "failed refresh becomes a visible error without hiding siblings");
    event(m, 0); gather(m, work); let stale = work[0]; event(m, 2); gather(m, work); check(work.len == 2 && !owner::complete(m, stale.ticket, 200, "999"), "input repair cancels the superseded retry and rejects its stale result"); all(m, work); check(m.published.error_visible == 0 && model::valid(m.published), "repair recovers a coherent completed group");
    check(owner::event_component(m, 0, generation) == 0, "retired fallback generation cannot retry after recovery"); owner::dispose(m); check(owner::stage(m, 1) == 0, "disposal revokes the composed group's controls"); }
