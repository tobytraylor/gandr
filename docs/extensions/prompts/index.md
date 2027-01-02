---
title: "CLI prompts / Extensions / Gandr"
description: "Native Goose prompts with deterministic fixtures and typed outcomes."
eyebrow: "EXTENSIONS / CLI PROMPTS"
---

# CLI prompts

An optional native Goose package for inline text, confirmation and single-select questions.

## One API, two input backends

The caller uses `prompts::text`, `prompts::confirm` and `prompts::select`. Initialize a session with fixture bytes for deterministic tests, or with `init_native` for the line-oriented native stdin/stdout backend. Native prompts flush before waiting and return typed accepted, cancelled, EOF, invalid or I/O-error outcomes.

## Buffered example

Feed `Ada`, `y`, and option `2` into a buffered session to answer all three questions without an interactive terminal. The assertions check the accepted text, confirmation and selected value.

<!-- gandr:example {"ref":"DocPromptsBasic"} -->
```goose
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
```
<!-- /gandr:example -->

**Output**
<!-- gandr:example {"ref":"DocPromptsBasicOutput"} -->
```text
Name: Ada
Continue?  [y/N] yes
Target:   1) native
  2) wasm
  3) both
wasm

```
<!-- /gandr:example -->

## Native-only behavior

`Native.goose` uses the same question functions after `init_native`. It is intentionally shown as source rather than a browser preview because it reads the process stdin and writes terminal output. The package keeps normal scrollback and does not require an alternate-screen TUI.

Pass `true` as the second argument to `init_native` to style questions and highlight the default choice. Gandr uses this for `gandr new --interactive`. Styling requires a compatible terminal on stdin and stdout and honors `NO_COLOR`.

<!-- gandr:example {"ref":"DocPromptsNative"} -->
```goose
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
```
<!-- /gandr:example -->

[Read the API guide →](guide.md)
