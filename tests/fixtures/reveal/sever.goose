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
    answer(m, work, 2); answer(m, work, 3); check(m.published.loading_content == 0, "inner readiness is local and the outer still waits for its own content");
    answer(m, work, 4); check(m.published.loading_content == 16, "leaving the outer group restores independent group membership");
    answer(m, work, 0); check(m.published.loading_content == 25 && model::renderable(m.published), "a Reveal behind Loading does not delay outer together minimal readiness");
    var html: u8[>..] = []; model::html(html, m.published); check(find(html, "Pending 10") >= 0 && find(html, "Outer pending") < 0, "released Loading content materializes its independent inner group fallback");
    answer(m, work, 1); check(m.published.loading_content == 31 && model::valid(m.published), "held later inner completion releases when its independent sequential frontier resolves");
    if argv.len > 2 { let image: model::State[1] = [m.published]; assert(write_file(argv[1], image.to_bytes())); var html: u8[>..] = []; model::html(html, m.published); assert(write_file(argv[2], html)); }
    owner::dispose(m); }
