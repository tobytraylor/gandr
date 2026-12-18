---
title: "Select and radio async choices / Gandr"
description: "Use controlled string choices to drive a dependent async signal."
eyebrow: "CONCEPTS"
---

# Select and radio async choices

A select or radio group updates one string signal and its dependent async result.

The control remains ordinary HTML: its `value` is read from
`event.currentTarget.value` and assigned to a string signal. The dependent
async function starts from that staged value and publishes the source and
result coherently.

The example contains both a select and a two-option radio group. Changing
either control updates the same choice; the second control is not a separate
state model or a JavaScript promise wrapper.

The local `confirm` function starts a numeric host request and returns the chosen text. Its started work must finish before the function completes, including the probe that does not contribute to the return value. See [async dependencies](async-dispatch.md) for this automatic join rule.

<!-- gandr:example {"ref":"ExampleAsyncChoicePlayer"} -->

**`Choice.gsx`**

```gsx
// A controlled select drives a string-valued async signal through the value
// change event ABI.
fn App() {
    signal choice: string = "basic";
    signal message: string = confirm(choice);
    return (
        <main>
            <label>
                Plan
                <select
                    value={choice}
                    onChange={(event) => choice = event.currentTarget.value}
                >
                    <option value="basic">Basic</option>
                    <option value="pro">Pro</option>
                </select>
            </label>
            <p>{message}</p>
            <fieldset>
                <legend>Plan (radio)</legend>
                <label><input
                        type="radio"
                        name="plan"
                        value="basic"
                        checked={choice == "basic"}
                        onChange={(event) => choice = event.currentTarget.value}
                    />Basic</label>
                <label><input
                        type="radio"
                        name="plan"
                        value="pro"
                        checked={choice == "pro"}
                        onChange={(event) => choice = event.currentTarget.value}
                    />Pro</label>
            </fieldset>
        </main>
    );
}
```


**`Functions.gsx`**

```gsx
// String parameters are supported for defined async functions. Host adapters
// remain scalar (i64); this function is ordinary generated Goose code.
extern async fn fetchNumber(id: i64) -> i64;

async fn confirm(choice: string) -> string {
    let probe = fetchNumber(choice.len);
    return choice;
}
```
<!-- /gandr:example -->

Completed server-rendered state resumes without refetching during hydration.
This first slice is intentionally static: dynamic option lists, collection
controls, richer async results and Loading/Errored boundaries remain separate
features.
