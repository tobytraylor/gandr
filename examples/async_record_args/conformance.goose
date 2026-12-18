import std;
import async_record_args_model;
import async_record_args_model_owner;
import async_record_args_model_tasks;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace model = async_record_args_model;
namespace owner = async_record_args_model_owner;
namespace tasks = async_record_args_model_tasks;
namespace q = async_tasks;
namespace av = async_values;

fn main() {
    var state = owner::begin();
    let work, ok = owner::take_work(state);
    assert(ok && work.kind == q::START && work.request.key == 17);
    assert(owner::complete(state, work.ticket, 200, "17"));
    assert(state.status == 2 && state.has_view);
    assert(state.published.v1.id == 17 && state.published.v2 == 17);
    print("PASS local async record argument ownership and nested forwarding");
    owner::dispose(state);

    // Malformed owned handles must fail validation before member() can assert.
    var payloads = av::Store {};
    var bad = tasks::begin_arguments(1, [0], 0, 1000, payloads);
    assert(bad.outcome.status == q::FAILED && bad.outcome.error.kind == q::INVALID);
    tasks::dispose(bad);
    payloads = av::Store {};
    let wrong_type = av::object(payloads, 101, [17, 0, 1]);
    bad = tasks::begin_arguments(1, [wrong_type], 0, 1000, payloads);
    assert(bad.outcome.status == q::FAILED && bad.outcome.error.kind == q::INVALID);
    tasks::dispose(bad);
    payloads = av::Store {};
    let bad_text = av::object(payloads, 100, [17, 0, 1]);
    bad = tasks::begin_arguments(1, [bad_text], 0, 1000, payloads);
    assert(bad.outcome.status == q::FAILED && bad.outcome.error.kind == q::INVALID);
    tasks::dispose(bad);
    payloads = av::Store {};
    let bad_bool = av::object(payloads, 100, [17, av::put_text(payloads, "Gandr"), 2]);
    bad = tasks::begin_arguments(1, [bad_bool], 0, 1000, payloads);
    assert(bad.outcome.status == q::FAILED && bad.outcome.error.kind == q::INVALID);
    tasks::dispose(bad);
    print("PASS invalid record, text and boolean cells reject without trapping");
}
