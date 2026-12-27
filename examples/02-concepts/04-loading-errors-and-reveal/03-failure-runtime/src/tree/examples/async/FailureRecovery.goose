// Runtime foundation demonstration, not the proposed Errored GSX API.
import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.failure_scopes;
import async_tasks.component_scopes;
import async_tasks.async_values;
namespace tasks = async_tasks;
namespace failures = failure_scopes;
namespace owners = component_scopes;

fn main() {
    var tree = owners::begin();
    let component = owners::add(tree, -1);
    let owner = owners::handle(tree, component);
    var state = failures::begin(tree, owner, 1);
    var scope = tasks::scope();
    var values = tasks::store(scope, 0 as i64);
    let first = tasks::start(scope, values, tasks::request(1, "/report"));
    print("loading");

    // A real adapter would complete this request on a later event-loop turn.
    assert(tasks::reject(scope, first.ticket,
        tasks::Error { kind: tasks::TRANSPORT, code: 500 }));
    let result = tasks::read(scope, values, first);
    let safe, safe_ok = failures::default_projection(result.error);
    assert(safe_ok && failures::fail(state, tree, owner,
        state.attempt, result.error, safe));
    let error, has_error = failures::public(state);
    assert(has_error);
    print("error: ", async_values::view(error.message));

    let reset, can_reset = failures::reset_cap(state, tree);
    assert(can_reset && failures::reset_with(state, tree, reset));
    let retained, has_retained = failures::public(state);
    assert(has_retained);
    print("retrying: ", async_values::view(retained.message));

    let retry = tasks::start(scope, values, tasks::request(1, "/report"));
    assert(tasks::resolve(scope, values, retry.ticket, 42));
    let recovered = tasks::read(scope, values, retry);
    assert(recovered.status == tasks::SUCCEEDED);
    assert(failures::complete(state, tree, owner, state.attempt));
    print("ready: ", recovered.value);
    assert(!failures::reset_with(state, tree, reset));
    print("stale reset rejected");
    tasks::dispose(scope);
    failures::dispose(state, tree, owner, state.attempt);
    owners::retire(tree, owner);
}
