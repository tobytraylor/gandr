import std;
import prompts from "..";

fn main() {
    var flow = prompts::Session {};
    prompts::init_native(flow);
    let name = prompts::text(flow, "Name:", "Guest", true);
    if name.status != prompts::Status.Accepted { print("name status not accepted"); return; }
    let confirmed = prompts::confirm(flow, "Continue?", false);
    if confirmed.status != prompts::Status.Accepted { print("confirm status not accepted"); return; }
    let options = ["native", "wasm", "both"];
    let target = prompts::select(flow, "Target:", options, 0);
    if target.status != prompts::Status.Accepted { print("target status not accepted"); return; }
    print("accepted name=", name.value, " confirmed=", confirmed.bool_value, " target=", target.value);
}
