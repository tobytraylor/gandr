import std;
import os;
import server_function_model;
import server_function_model_owner;
import server_function_model_rpc;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace av = async_values;
namespace model = server_function_model; namespace owner = server_function_model_owner; namespace q = async_tasks;
fn main() {
    var state = owner::begin(); var work: q::Work[>..] = [];
    loop { let w, ok = owner::take_work(state); if !ok { break; } if w.kind == q::START { work.push(w); } }
    assert(work.len == 2 && !state.has_view);
    for w in work { assert(w.request.operation == 1); assert(starts_with(w.request.bytes[..w.request.size], "/compiled-async/input/")); }
    print("PASS native SSR invokes generated server bodies directly and dispatches only their backend capabilities");
    for w in work { var text: u8[>..] = []; format(text, w.request.key); assert(owner::complete(state, w.ticket, 200, text)); }
    assert(model::valid(state.published) && state.published.v0 == 17 && state.published.v4 == 17350750 && state.published.v5 == 51 && state.published.v6 == 0 && state.published.v7 == 1 && state.published.v8 == 0);
    print("PASS native server-only helpers feed coherent component results");
    assert(av::view(state.published.v9) == "Gandr");
    print("PASS a source-less async signal completes its owned text during native SSR");
    var corrupt = state.published; corrupt.v7 = 2; assert(!model::valid(corrupt));
    print("PASS noncanonical boolean fields reject native component resumption");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [state.published]; assert(write_file(argv[1], image.to_bytes())); }
    owner::stage(state, 0); owner::flush(state); work.clear();
    loop { let w, ok = owner::take_work(state); if !ok { break; } if w.kind == q::START { work.push(w); } }
    assert(work.len == 2); owner::dispose(state); var cancellations = 0;
    loop { let w, ok = owner::take_work(state); if !ok { break; } if w.kind == q::CANCEL_SCOPE { cancellations++; } }
    assert(cancellations == 2 && !owner::complete(state, work[0].ticket, 200, "999"));
    print("PASS native owner disposal drains backend cancellation and rejects late server results");
    assert(server_function_model_rpc::select("/_gsx/rpc/privateScore") == -1);
    print("PASS native generated registry does not expose private server helpers by name");
}
