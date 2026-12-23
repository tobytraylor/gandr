import std;
import os;
import __MODEL__;
import __MODEL___owner;
import async_tasks from "__TASKS__";
namespace model = __MODEL__; namespace owner = __MODEL___owner; namespace q = async_tasks;
fn check(v: bool, s: const u8[:]) { assert(v); print("PASS ", s); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work, status: i32 = 200) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, status, body)); }
fn all(m: owner::Owner&, work: const q::Work[:]) { for w in work { answer(m, w); } }
fn save(m: const owner::Owner&, path: const u8[:]) { let s: model::State[1] = [m.published]; assert(write_file(path, s.to_bytes())); }
fn event(m: owner::Owner&, id: i32) { owner::stage(m, id); owner::flush(m); }
fn main() { let argv = args(); var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work);
    check(work.len == 4 && m.published.loading_content == 0, "inverse error wrapper starts guarded and independent work together"); if argv.len > 1 { save(m, argv[1]); }
    answer(m, work[0], 500); check(m.published.error_visible == 1 && m.published.loading_content == 1 && !model::valid(m.published), "handled first failure reveals through outer Loading without marking failed data ready");
    check((m.published.ready & 8) == 0 && !owner::visible(m, 1) && owner::visible(m, 2), "only the error fallback has visible event authority");
    var html: u8[>..] = []; model::html(html, m.published); check(find(html, "Panel failed") >= 0 && find(html, "Guarded panel pending") < 0 && find(html, "Sibling pending") >= 0, "outer Loading shows the handled error while sibling still waits");
    let stale = work[1]; answer(m, work[2]); answer(m, work[3]); check(model::valid(m.published) && m.published.loading_content == 3, "safe error output and independent sibling form a valid completed image"); if argv.len > 3 { save(m, argv[3]); }
    var corrupt = m.published; corrupt.loading_content = 2; check(!model::valid(corrupt), "a completed error snapshot cannot hide its fallback behind outer Loading");
    var resumed = owner::restore(m.published); var none: q::Work[>..] = []; gather(resumed, none); check(none.len == 0 && !resumed.closed, "completed inverse-error state resumes without retrying"); owner::dispose(resumed);
    check(!owner::complete(m, stale.ticket, 200, "999") && owner::stage(m, 0) == 0, "cancelled guarded completion and hidden content event reject");
    let epoch = m.published.error_generation; event(m, 2); gather(m, work); check(work.len == 2 && m.published.error_visible == 1, "retry retains the visible error while starting only guarded work");
    check(owner::event_component(m, 2, epoch) == 0, "pending retry revokes duplicate reset authority"); all(m, work); check(m.published.error_visible == 0 && m.published.v3 == 14 && model::valid(m.published), "successful retry reveals valid content through existing outer range"); if argv.len > 2 { save(m, argv[2]); }
    event(m, 0); check(m.published.v2 == 1, "guarded local state can update after recovery"); event(m, 5); gather(m, work); check(work.len == 2 && m.published.error_visible == 0, "refresh retains successful content until a failure is observed"); answer(m, work[0], 500); check(m.published.error_visible == 1 && m.published.v2 == 1, "failed refresh preserves owned local state behind error output");
    let before = m.published.error_generation; event(m, 2); gather(m, work); answer(m, work[0], 500); check(m.published.error_generation > before && m.published.error_visible == 1, "failed retry renews fallback authority without a Loading spinner");
    event(m, 6); gather(m, work); all(m, work); check(m.published.error_visible == 0 && m.published.v2 == 1 && model::valid(m.published), "source repair recovers while retaining local state");
    check(owner::event_component(m, 2, before) == 0, "old fallback reset cannot act after recovery"); owner::dispose(m); check(owner::stage(m, 5) == 0, "disposal revokes guarded and outer controls"); }
