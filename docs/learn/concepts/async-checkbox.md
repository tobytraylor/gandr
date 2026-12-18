---
title: "Checkbox-driven async reads / Gandr"
description: "Use a typed checkbox event to update a boolean signal and its dependent async result."
eyebrow: "CONCEPTS"
---

# Checkbox-driven async reads

A normal checkbox can drive an async computation while source and result publish coherently.

An ordinary checkbox can update a boolean signal that is also an input to an
async function. Gandr keeps the event payload typed as
`event.currentTarget.checked`. Flushing the staged input starts the next async
read; the new source and its result become visible together when ready.

The example below is a complete source-backed application. Toggle the control
to see the new async result arrive; the browser does not refetch the completed
SSR snapshot during hydration.

<!-- gandr:example {"ref":"ExampleAsyncCheckboxPlayer"} -->

**`Component.gsx`**

```gsx
fn App() {
    signal enabled = true;
    signal result = loadChecked(enabled);
    return (
        <main>
            <label>
                <input
                    type="checkbox"
                    checked={enabled}
                    onChange={(event) => enabled = event.currentTarget.checked}
                />
                Enabled
            </label>
            <p>{result}</p>
        </main>
    );
}
```


**`Functions.gsx`**

```gsx
// The source is boolean, while the async result is an ordinary numeric value.
// The existing capability adapter receives the selected value as the request key.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadChecked(enabled: bool) -> i64 {
    let result = fetchNumber(enabled ? 1: 0);
    return result;
}
```
<!-- /gandr:example -->

This async-view slice accepts checked events on static checkbox inputs.
Select/radio controls in this profile and keyed/collection checkbox events are
unsupported. They are tracked on the [roadmap](../../design/release-plan.md).
