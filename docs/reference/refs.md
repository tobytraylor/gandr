---
title: "DOM refs / Gandr"
description: "Focus an HTML element through a compiler-owned logical reference."
eyebrow: "COMPOSITION REFERENCE"
---

# DOM refs

A ref names an element owned by a component instance. Declare a typed slot,
attach it to the target, and invoke its supported operation from an event.
Here the button moves focus to the input rather than updating reactive state.

<!-- gandr:example {"ref":"ExampleLogicalRefsPlayer"} -->

**`examples/reactivity/LogicalRef.gsx`**

```gsx
fn App() {
    ref field: HTMLElement;
    return (
        <main>
            <input ref={field} aria-label="Target" />
            <button onClick={() => field.focus()}>Focus input</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## Supported operations

The current type is `HTMLElement` and the current operation is `focus()`.
This is an event action, not an expression returning a GSX value. Its handler
must begin with that operation; it may then assign or compound-update scalar
`i64`/`bool` signals in a fully static default page. The event must not require a
value payload. Ordinary click handlers work; input-change payload handlers reject.

Focus runs before model staging. If it fails, the existing staged queue remains
unchanged. Focusin/focusout events raised by the binding wait until the outer
export returns; their writes join the same scheduled microtask publication.
See the [focus and scalar writes example](/learn/examples/ref-focus-writes).
Helper/callback calls, text/record writes, [`flush()`](flush.md), [`latest()`](latest.md), multiple focus
operations and Show/keyed composition remain excluded.

Each declaration attaches exactly once. A page supports at most sixteen slots;
two instances of the same component receive distinct slots. The compiler
rejects unattached or repeated attachments and attempts to store a ref in a
signal, pass it as a prop, or capture it through a callback.

## Rendering and lifetime

Server rendering emits an inert marker. A resumed browser client resolves it
inside its own mounted app, without serializing a DOM handle into the native
state image. Disposing that app invalidates its binding scope; later events do
not focus a node. Separate mounted apps cannot resolve each other's slots.

A missing target rejects activation. An incompatible node or a throwing browser
operation reports a checked failure without publishing a reactive update.
The browser bridge records these failures in `gooseSolid.metrics.refFailures`;
the generated client exposes a numeric diagnostic for the latest dispatch.
This first slice does not provide a recoverable GSX outcome value for focus.

## Limits

Refs currently use the static synchronous profile. Keyed/dynamic nodes, async
owners, action profiles, SVG targets, ref props/callbacks and other DOM methods are unsupported.
Use [component callbacks](callbacks.md) for application operations and
[context](context.md) for values or operations required from an ancestor.
