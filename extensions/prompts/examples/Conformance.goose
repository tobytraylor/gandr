import std;
import prompts from "..";

fn main() {
    var s = prompts::Session {};
    prompts::init(s, "\n");
    let fallback = prompts::text(s, "Name", "Guest", false);
    assert(fallback.status == prompts::Status.Accepted && fallback.value == "Guest");

    prompts::init(s, "\n");
    let invalid_text = prompts::text(s, "Required", "", true);
    assert(invalid_text.status == prompts::Status.Invalid);

    prompts::init(s, "\x03\n");
    let cancelled = prompts::text(s, "Name");
    assert(cancelled.status == prompts::Status.Cancelled);

    prompts::init(s, "");
    let eof = prompts::confirm(s, "Continue");
    assert(eof.status == prompts::Status.EndOfInput);

    prompts::init(s, "maybe\n");
    let invalid_confirm = prompts::confirm(s, "Continue");
    assert(invalid_confirm.status == prompts::Status.Invalid);

    let options = ["native", "wasm", "both"];
    prompts::init(s, "\n");
    let default_choice = prompts::select(s, "Target", options, 2);
    assert(default_choice.status == prompts::Status.Accepted && default_choice.index == 2);

    prompts::init(s, "both\n");
    let label_choice = prompts::select(s, "Target", options);
    assert(label_choice.status == prompts::Status.Accepted && label_choice.index == 2);

    prompts::init(s, "9\n");
    let bad_choice = prompts::select(s, "Target", options);
    assert(bad_choice.status == prompts::Status.Invalid);
    print("prompt conformance passed");
}
