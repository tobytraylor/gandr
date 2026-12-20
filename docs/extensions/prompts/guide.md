---
title: "CLI prompts / Gandr"
description: "The bounded native prompt package and its deterministic test backend."
eyebrow: "OPTIONAL EXTENSION"
---

# CLI prompts API

Inline native questions with typed outcomes and a deterministic fixture backend.

The optional `extensions/prompts` package provides one small API for inline
questions:

```goose
let name = prompts::text(flow, "Name:");
let confirmed = prompts::confirm(flow, "Continue?");
let target = prompts::select(flow, "Target:", options, 0);
```

Use `init` with input bytes for deterministic tests. Use `init_native` to write
and flush prompts and read ordinary line-oriented native input. Results carry a
typed `Status`, owned accepted text, a selected index, and `bool_value` for
confirmation.

The first slice intentionally does not provide passwords, multiselect,
autocomplete, terminal editing, raw-mode signal handling or an alternate-screen
TUI. The Gandr CLI uses these functions for `gandr new --interactive`; ordinary scaffold flags stay noninteractive.

## Verified source

The Basic example and its terminal output are checked by `tests/prompts.py` and
rendered from the package source:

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

Native-only behavior is rendered from the same source-backed registry. It is
compile-only in the documentation because it reads process stdin:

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

## Create a project

Run `gandr new --interactive` to use the native questionnaire. A supplied path,
`--template`, or `--with=ui` fills that answer in advance. The summary must be
confirmed before copying; cancellation, EOF or invalid answers create no project.
See [quick start](../../learn/quick-start.md) for the installed command and
[the actual questionnaire source](../../../packages/cli/scaffold_questions.goose).
