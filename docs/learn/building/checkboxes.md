---
title: "Checkboxes / Gandr"
description: "Typed checkbox events and reactive DOM property updates."
eyebrow: "BUILDING APPS"
---

# Typed checkbox events

Keep checkbox state in a signal and read the typed checked value from its change event.

## A first form control
The supported default profile accepts a static checkbox, a boolean checked
binding and a named change-event parameter. Write the source signal from
`event.currentTarget.checked`. The compiler supplies a typed boolean payload;
application code does not manipulate browser handles or subscriptions.

<!-- gandr:example {"ref":"ExampleCheckboxPlayer"} -->

**`examples/reactivity/examples/Checkbox.gsx`**

```gsx
fn App() {
    signal agreed = false;
    signal count = 0;
    return (
        <main>
            <button onClick={() => agreed = true}>Accept</button>
            <button onClick={() => agreed = false}>Reject</button>
            <label>
                <input
                    type="checkbox"
                    checked={agreed}
                    onChange={(event) => agreed = event.currentTarget.checked}
                />
                Accept terms
            </label>
            <p>{agreed}</p>
            <p>Unrelated count: {count}</p>
            <button onClick={() => count++}>Unrelated update</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## Publication and properties
A change stages the same kind of source write as a button. Ordinary reads remain
committed until publication. The generated client updates the input's checked
property before running dependent effects. Native HTML includes a checked
attribute only when the initial value is true. Initial activation retains the
existing DOM and does not rewrite the checkbox.

## Scope and limits
The default profile also supports bounded text inputs, single selects, radio
groups and local submission with native required validation. See
[Forms and submission](forms.md). Broader validation, form serialization
and server mutations are outside this profile. Static async-view checkbox events
can also drive dependent async reads; see [checkbox-driven async reads](../concepts/async-checkbox.md).
Static select and radio controls use the same typed value event path; see
[select and radio async choices](../concepts/async-choice.md) and the
[forms reference](../../reference/forms.md).
The bounded keyed-record profile also supports typed checkbox handlers while
preserving row identity. Experimental collection checkbox handlers remain
unsupported; see [keyed row checkbox state](../concepts/keyed-checkbox.md).
Typed callback ownership and general browser bindings have separate contracts.

See [signals](../../reference/signal.md), [flush](../../reference/flush.md) and the
[checked example](../../../examples/reactivity/examples/Checkbox.gsx).
