// Native, opt-in questions. File creation stays in the shared scaffold path.
namespace scaffold_questions;
import std;
import os;
import prompts from "../../extensions/prompts";
import .scaffolding;

root struct Answers { path: u8[>..] = [], template: u8[>..] = [], extension: u8[>..] = [], accepted: bool = false }

fn require_answer(answer: const prompts::Result&) {
    if answer.status == prompts::Status.Accepted { return; }
    if answer.status == prompts::Status.Cancelled { write_stderr("gandr: scaffolding cancelled\n"); exit(130); }
    if answer.status == prompts::Status.EndOfInput { write_stderr("gandr: input ended; no project created\n"); exit(1); }
    if answer.status == prompts::Status.IoError { write_stderr("gandr: cannot read input; no project created\n"); exit(1); }
    write_stderr("gandr: invalid answer; rerun new --interactive or use explicit scaffold flags\n"); exit(2);
}

fn ask(answers: Answers&, path: const u8[:], template: const u8[:], extension: const u8[:]) {
    answers.path.append(path); answers.template.append(template); answers.extension.append(extension);
    var flow = prompts::Session {}; prompts::init_native(flow, true);
    prompts::write_label(flow, "Create a Gandr project", prompts::Style.Accent); print("");
    if answers.path.len == 0 {
        let result = prompts::text(flow, "Project directory [gandr-app]:", "gandr-app", true); require_answer(result);
        answers.path.append(result.value);
    }
    if answers.template.len == 0 {
        let result = prompts::select(flow, "Template [1]:", ["minimal", "filesystem-site"], 0); require_answer(result);
        answers.template.append(result.value);
    }
    if answers.template == "minimal" && answers.extension.len == 0 {
        let result = prompts::confirm(flow, "Include the UI Button component?", false); require_answer(result);
        if result.bool_value { answers.extension.append("ui"); }
    }
    if !scaffolding::valid_selection(answers.template, answers.extension) {
        write_stderr("gandr: unsupported template/extension selection; no project created\n"); exit(2);
    }
    prompts::write_label(flow, "Directory:"); print(" ", answers.path);
    prompts::write_label(flow, "Template:"); print(" ", answers.template);
    prompts::write_label(flow, "Extension:"); print(" ", if answers.extension.len == 0 { "none" } else { answers.extension });
    let confirmation = prompts::confirm(flow, "Create project?", true); require_answer(confirmation);
    answers.accepted = confirmation.bool_value;
    if !answers.accepted { print("Scaffolding cancelled; no project created."); }
}
