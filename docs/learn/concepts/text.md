---
title: "Owned text and inputs / Gandr"
description: "Use bounded text signals, live props and typed input events."
eyebrow: "CONCEPTS"
---

# Owned text and inputs

Text uses the same staged signal model as numbers and booleans.

## Own the value

<!-- gandr:example {"ref":"ExampleOwnedTextPlayer"} -->

**`examples/text/OwnedText.gsx`**

```gsx
fn TextLabel(text: string) { return (
        <p>{text}</p>
    );
}
fn OwnedTextDemo() {
    signal name = "Goose";
    signal label = name == "" ? "Empty": name;
    return (
        <main>
            <TextLabel text={label} />
            <button onClick={() => name = "Gandr"}>Change</button>
        </main>
    );
}
```
<!-- /gandr:example -->

A string signal owns its UTF-8 bytes. Assignment stages a replacement; reads
remain committed until the ordinary flush. Derived values and read-only props
follow the source. Equal bytes suppress redundant downstream DOM writes,
regardless of where the string was constructed. `text.len` measures UTF-8 bytes,
not characters or JavaScript UTF-16 code units.

[Run the owned text example](../../../examples/text/OwnedText.gsx). The current bound is 256
UTF-8 bytes per value. Invalid or oversized values reject rather than truncate.
This is a bounded first slice, not a general string library.

## Read a text control

<!-- gandr:example {"ref":"ExampleTextInputsPlayer"} -->

**`examples/text/TextInputs.gsx`**

```gsx
fn TextInputsDemo() {
    signal text = "Gandr";
    signal message = text == "" ? "Enter some text": text;
    return (
        <main>
            <label>Text<input
                    type="text"
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <label>Notes<textarea
                    value={text}
                    onInput={(event) => text = event.currentTarget.value}
                />
            </label>
            <p>{message}</p>
            <button onClick={() => text = ""}>Clear</button>
        </main>
    );
}
```
<!-- /gandr:example -->

`value` controls the DOM property; `onInput` receives a typed
`event.currentTarget.value`. The same syntax works for static text/search inputs
and textarea. There is no second two-way binding form. In the
[live preview](../../../examples/text/TextInputs.gsx), editing either control updates the other
and the derived message.

The browser bridge waits for IME composition to finish, preserves selection
when writing an active control and skips equal property writes. More than 256
UTF-8 bytes is rejected without publishing a partial value. The edited control
may temporarily show that rejected input until a later valid edit or controlled
write; application validation UI remains a separate feature.

## Pass text to the backend

The [complete dashboard](../../../examples/apps/dashboard/README.md) adds a Metric lookup panel. Its
ordinary text signal feeds `loadMetric(query)`, a shared async function that
calls `metricByName(query)` on the server. Native rendering invokes it in
process; the browser uses a generated checked RPC packet. The argument is
copied into owned storage before a suspension can outlive its caller.

Changing the query supersedes older work; stale results cannot overwrite a
newer query. While waiting, the previous coherent view remains visible.
Unknown and empty names produce no match. The sample has a deterministic
HTTP service, not a database or an authenticated search API.

## Read the contract

[Text reference](../../reference/text.md) covers value bounds, control support and
wire limits. [Full-stack async UI](../building/full-stack-boundaries.md) covers
Loading, Errored, Reveal and cancellation across native/browser targets.


## Multiline values use the same contract

The example above already connects an input and a textarea to the same signal.
Their edits flow through the same typed `onInput` event and staged publication.
A textarea differs in presentation and native HTML escaping, not in how its
value becomes reactive.

The [multiline and Unicode section](/learn/examples/text-inputs#textarea) adds
line breaks, escaped text and a controlled reset on the existing element.
Its source remains available as an advanced variant within the same
[controlled-text walkthrough](/learn/examples/text-inputs). Use one owned string
and ordinary control properties; there is no second binding model to learn.
