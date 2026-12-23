import std;
import os;
import reveal_model;
import reveal_model_owner;
import async_tasks from "__TASKS__";
namespace model = reveal_model; namespace owner = reveal_model_owner; namespace q = async_tasks;
fn check(v: bool, message: const u8[:]) { assert(v); print("PASS ", message); }
fn gather(m: owner::Owner&, work: q::Work[>..]&) { loop { let w, ok = owner::take_work(m); if !ok { break; } if w.kind == q::START { work.push(w); } } }
fn answer(m: owner::Owner&, work: const q::Work[:], i: i64) { for j in 2 { let w = work[i * 2 + j]; var body: u8[>..] = []; format(body, w.request.key); assert(owner::complete(m, w.ticket, 200, body)); } }
fn main() { let argv = args(); var m = owner::begin(); var work: q::Work[>..] = []; gather(m, work); check(work.len == 10, "all deep or severed slots start eagerly");
    check(model::loading_fallbacks(m.published) == 1, "collapsed outer hides every fallback in later composite slots");
    answer(m, work, 2); answer(m, work, 1); answer(m, work, 4); check(m.published.loading_content == 0, "three-level ready descendants cannot escape the outer hold");
    answer(m, work, 0); check(m.published.loading_content == 7 && model::loading_fallbacks(m.published) == 8, "middle together releases at deepest natural minimal readiness while outer waits for completion");
    var invalid = m.published; invalid.loading_content |= 16; check(!model::renderable(invalid), "three-level sequential footer cannot appear before full composite completion");
    answer(m, work, 3); check(m.published.loading_content == 31 && model::valid(m.published), "deep completion advances the entire composite frontier");
    if argv.len > 2 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::dispose(m); }
