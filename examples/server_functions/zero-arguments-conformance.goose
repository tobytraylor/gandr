import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import server_function_model_browser_tasks;
import zero_argument_ids;
namespace remote = server_function_model_browser_tasks; namespace q = async_tasks; namespace av = async_values;
fn main() {
    var invocation = remote::begin_arguments(zero_argument_ids::NAME, []);
    let request, ready = q::take_work(invocation.scope);
    assert(ready && request.kind == q::START && request.request.operation == 2);
    let packet = request.request.bytes[..request.request.size];
    assert(packet.len > 1 && packet[packet.len - 1] == '\n' && find(packet, "\n") == packet.len - 1);
    print("PASS zero-argument browser references preserve an empty body after the URL separator");
    assert(remote::complete(invocation, request.ticket, 200, "GSX1\n5:Gandr\n"));
    let text = av::get_text(invocation.payloads, invocation.outcome.value);
    assert(invocation.outcome.status == q::SUCCEEDED && av::view(text) == "Gandr");
    print("PASS zero-argument browser references decode their owned string result");
    invocation = remote::begin_arguments(zero_argument_ids::NAME, [0]);
    assert(invocation.outcome.status == q::FAILED && invocation.outcome.error.kind == q::INVALID);
    print("PASS zero-argument browser references reject extra host arguments before dispatch");
}
