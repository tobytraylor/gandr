---
title: "Selected dependencies"
description: "Keep synchronous derived signals precise without giving up conservative safety."
eyebrow: "LEARN"
---

# Selected dependencies

Keep synchronous derived signals precise without giving up conservative safety.

Gandr keeps a conservative dependency union for every derived signal, then
uses a more precise active dependency mask when the compiler can prove a
conditional expression is safe to lower:

<!-- gandr:example {"ref":"ExampleConditionalMemoPlayer"} -->

**`examples/reactivity/ConditionalMemo.gsx`**

```gsx
// A synchronous conditional memo tracks the selected branch at runtime.
// Changing the inactive branch does not recompute the selected value.
fn App() {
    signal useLeft = true;
    signal left = 10;
    signal right = 20;
    signal selected = useLeft ? left: right;

    return (
        <section>
            <p>Selected: <strong>{selected}</strong></p>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => useLeft = !useLeft}>Switch branch</button>
        </section>
    );
}
```
<!-- /gandr:example -->

While useLeft is true, changing left can recompute selected, but changing
right does not. Switching the condition updates the active mask, so later
changes to right become relevant. The value is still correct at every
publication, and the conservative union remains available for validation and
downstream propagation.

This optimization is recursive for conditionals nested directly inside other
conditionals. Operators, member/index expressions and opaque helper calls use
the conservative dependency union for now; this is a safe fallback and does
not reject those expressions. The current increment applies to synchronous
scalar memos; async ownership and dynamic component graphs have separate
contracts.

See the runnable [Conditional Memo example](../../../examples/reactivity/ConditionalMemo.gsx)
and the [signal reference](../../reference/signal.md).
