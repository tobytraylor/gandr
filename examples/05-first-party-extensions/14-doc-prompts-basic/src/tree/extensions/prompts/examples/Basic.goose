import std;
import prompts from "..";

fn main() {
    let input = "Ada\ny\n2\n";
    var flow = prompts::Session {};
    prompts::init(flow, input);
    let name = prompts::text(flow, "Name:", "Guest", true);
    let confirmed = prompts::confirm(flow, "Continue?", false);
    let options = ["native", "wasm", "both"];
    let target = prompts::select(flow, "Target:", options, 0);
    assert(name.status == prompts::Status.Accepted && name.value == "Ada");
    assert(confirmed.status == prompts::Status.Accepted && confirmed.bool_value);
    assert(target.index == 1 && target.value == "wasm");
    print(flow.transcript);
}
