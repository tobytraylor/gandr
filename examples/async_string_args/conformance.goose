import std;
import os;
import async_string_args_model;
import async_string_args_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = async_string_args_model;
namespace view = async_string_args_model_owner;
namespace q = async_tasks;
fn main() {
    var state = view::begin(0);
    var work: q::Work[>..] = [];
    loop { let item, ok = view::take_work(state); if !ok { break; } if item.kind == q::START { work.push(item); } }
    assert(work.len == 2 && work[0].request.key == 3 && work[1].request.key == 4);
    assert(view::complete(state, work[1].ticket, 200, "4"));
    assert(view::complete(state, work[0].ticket, 200, "3"));
    assert(state.has_view && state.status == q::SUCCEEDED && model::valid(state.published));
    var html: u8[>..] = []; model::html(html, state.published);
    assert(find(html, "Ada") >= 0);
    var image: model::State[1] = [state.published];
    assert(write_file("build/async-string-args/state.bin", image.to_bytes()));
    print("PASS bounded string argument survives two async waits and out-of-order completion");
}
