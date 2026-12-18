import std;
import prompts from "..";

fn main() {
    var flow = prompts::Session {};
    prompts::init_native(flow);
    let result = prompts::text(flow, "Name:");
    assert(result.status == prompts::Status.IoError);
    print("native io error passed");
}
