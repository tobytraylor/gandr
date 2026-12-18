---
title: "Forms / Gandr reference"
description: "The bounded select, radio and submit contract."
eyebrow: "DOM REFERENCE"
---

# Forms

Use value and checked properties with typed change events; submit through a local signal-writing handler.

## Single select

Use `value={selection}` on `select`, direct `option` children with static string
values, and `onChange={(event) => selection = event.currentTarget.value}`.
Initial native HTML selects the matching option. Later commits update the DOM
value property. Multi-select, option groups and dynamic options are not supplied.

## Focus and blur

Static `input`, `textarea`, `select` and `button` elements may use
`onFocus={() => ...}` and `onBlur={() => ...}`. These handlers take no event
payload; their ordinary signal writes are staged and committed by the existing
event scheduler. Typed payloads, async owners, keyed rows and collections are
rejected. The source-backed preview is the catalog example
`examples/forms/Focus.gsx`:

<!-- gandr:example {"ref":"ExampleFocusEventsPlayer"} -->

**`examples/forms/Focus.gsx`**

```gsx
fn App() {
    signal focused = false;
    signal touched = false;
    return (
        <main>
            <label>Name</label>
            <input
                type="text"
                onFocus={() => focused = true}
                onBlur={() => { focused = false; touched = true; }}
            />
            <p>Focused: {focused}</p>
            <p>Touched: {touched}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Radio groups

Use a static `type="radio"`, a shared `name`, an explicit string `value` and a
boolean `checked` expression. A named onChange event exposes currentTarget.value.
The host delivers only the checked option's value; Goose owns the staged write
and dependent checked-property updates. Native HTML includes checked only when
true. See the [complete example](../../examples/forms/Preferences.gsx).

## Submission

`form` accepts `onSubmit={() => ...}` with the existing synchronous signal-writing
handler syntax. The host prevents native navigation before dispatching that
handler. Native constraint validation runs first; invalid required fields do not
produce a submit event. A `type="submit"` button or Enter uses this path.
There is no submit-event object, FormData API or automatic server call in this
slice. Other in-form actions should use `type="button"`.

Boolean `required` follows presence/absence semantics, like disabled. Field values
use existing bounded256-byte UTF-8 owned storage and the existing typed text ABI.
Form pages have manifest17 / forms-v1 and a distinct schema marker; other profile
formats are unchanged. Existing text and checkbox authoring forms remain.

## Scope

Default static components only. Async/keyed/collection controls, dynamic options,
files, native reset synchronization, domain validation and server mutations are
outside this profile. No new bidirectional binding alias or reactive resource API.
The [Learn guide](../learn/building/forms.md) includes the runnable source-backed player.


## Textarea

Use `textarea value={text}` with `onInput={(event) => text = event.currentTarget.value}` in the default synchronous profile. The value is bounded owned UTF-8 text. Author its initial content through the value binding; do not also supply textarea children. See the [controlled multiline example](../../examples/reactivity/TextArea.gsx).


## Keyboard keys in text controls

Use `onKeyDown={(event) => lastKey = event.key}` on a supported text input or textarea. The key is bounded owned UTF-8 text, including named keys such as Enter and Escape. Reading a key does not prevent native typing or other browser defaults.

<!-- gandr:example {"ref":"ExampleKeyboardPlayer"} -->

**`examples/reactivity/Keyboard.gsx`**

```gsx
fn Keyboard() {
    signal lastKey = "";
    return (
        <main>
            <label>Last key
                <input onKeyDown={(event) => lastKey = event.key} />
            </label>
            <p>{lastKey}</p>
            <button onClick={() => lastKey = ""}>Reset</button>
        </main>
    );
}
fn App() { return (
        <Keyboard />
    );
}
```
<!-- /gandr:example -->

This slice exposes key text only. Modifier/code fields, preventDefault authoring and keyed/async/collection handlers are not supported here.
