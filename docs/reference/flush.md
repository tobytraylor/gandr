---
title: "flush / Gandr"
description: "Publish staged event writes through the supported scheduling path."
eyebrow: "REACTIVITY REFERENCE"
---

# flush

Publish staged event writes through the supported scheduling path.

## Default scheduling
Browser event writes normally publish in a microtask. Sources and memos commit before DOM bindings and effects. Multiple writes in the same event can accumulate without exposing partial committed state.

## Explicit publication
The synchronous event profile accepts flush() to publish queued writes immediately. The generated async owner also has a host flush entry that starts a held refresh, but cannot force unavailable data to resolve synchronously.

## Synchronous scopes
Use [`flush() { ... }`](flush.md) for a synchronous scope. Writes remain staged inside it;
the scope drains when its block finishes. A nested scope drains independently,
so its outer continuation can read the newly committed values. [`latest(...)`](latest.md)
still previews staged values without publishing them.

<!-- gandr:example {"ref":"ExampleFlushScopesPlayer"} -->

**`examples/reactivity/FlushScopes.gsx`**

```gsx
// Synchronous flush scopes use Goose trailing blocks and committed reads.
fn App() {
    signal count = 0;
    signal insideSeen = -1;
    signal afterInner = -1;
    signal afterScope = -1;
    signal previewed = -1;
    effect(count) { value => print("effect=", value); }
    return (
        <main>
            <p>Count: {count}</p>
            <p>Committed read inside scope: {insideSeen}</p>
            <p>After inner scope: {afterInner}</p>
            <p>After outer scope: {afterScope}</p>
            <p>Staged preview: {previewed}</p>
            <button
                onClick={
                    () => {
                        count = 1;
                        flush() {
                            insideSeen = count;
                            count = 2;
                            previewed = latest(count);
                            flush() { count = 3; }
                            afterInner = count;
                        }
                        afterScope = count;
                        flush() {}
                    }
                }
            >Nested flush</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## Limits
Event-source flush inside async-view and collection authoring is rejected. A
flush cannot force pending I/O to finish. Return-valued callbacks and `onFlush`
are not implemented; this bounded slice is not full Solid 2.0 conformance.

## Related entries
See [latest](latest.md) for preview without publication, the [reactivity guide](../learn/concepts/reactivity.md), and [rendering](../learn/building/rendering.md) for held async views.
