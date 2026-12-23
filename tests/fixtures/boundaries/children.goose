import std;
import os;
import __MODEL__;
import __MODEL___owner;
import async_tasks from "__TASKS__";
namespace model = __MODEL__; namespace owner = __MODEL___owner; namespace q = async_tasks;
fn check(v: bool, s: const u8[:]) { assert(v); print("PASS ", s); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { work.clear(); loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, w: q::Work) { var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); }
fn save(m: const owner::Owner&, path: const u8[:]) { let s: model::State[1] = [m.published]; assert(write_file(path, s.to_bytes())); }
fn main() { let argv = args(); var m = owner::begin(); var work: q::Work[>..] = [];
    check(m.has_view && m.published.loading_content == 3 && !model::valid(m.published), "zero-field direct wrappers expose leaf fallbacks immediately");
    if argv.len > 1 { save(m, argv[1]); }
    var html: u8[>..] = []; model::html(html, m.published); check(find(html, "First panel pending") >= 0 && find(html, "Second panel pending") >= 0 && find(html, "Outer shell pending") < 0 && find(html, "Wrapper pending") < 0, "only nearest pending leaf fallbacks appear");
    gather(m, work); check(work.len == 4, "direct nested boundaries start both independent request pairs eagerly");
    answer(m, work[2]); answer(m, work[3]); check(m.published.loading_content == 11 && m.published.v2 == 54, "natural sibling reveals through direct boundary wrappers without waiting for first leaf");
    answer(m, work[0]); answer(m, work[1]); check(m.published.loading_content == 15 && model::valid(m.published) && m.published.v1 == 14, "all direct nested scopes complete with valid shared state");
    if argv.len > 2 { save(m, argv[2]); }
    var restored = owner::restore(m.published); gather(restored, work); check(work.len == 0 && !restored.closed, "direct boundary image resumes without work"); owner::dispose(restored);
    owner::stage(m, 0); owner::flush(m); gather(m, work); check(work.len == 4 && m.published.v0 == 3, "shared source refresh retains the committed subtree"); answer(m, work[2]); answer(m, work[3]); check(m.published.v0 == 3 && m.published.v2 == 54, "shared source does not tear while another leaf remains pending"); answer(m, work[0]); answer(m, work[1]); check(m.published.v0 == 4 && m.published.v1 == 18 && m.published.v2 == 58, "shared refresh publishes coherent values through direct wrappers"); owner::dispose(m); check(owner::stage(m, 0) == 0, "disposal revokes direct-boundary controls"); }
