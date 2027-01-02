---
title: "Reactivity / Gandr"
description: "Signals describe current values and the computations that depend on them."
eyebrow: "CONCEPTS"
---

# Reactivity

Signals describe current values and the computations that depend on them.

## Declare a signal

`signal count = 0` declares a writable value. Read it by name in the markup.
Select a step to see what changes, then choose **Preview** to run that
version of the Counter.

<!-- gandr:example {"ref":"ReactivityWalkthrough","kind":"illustration"} -->
**Basic Signal**

```gsx
fn Counter() {
    signal count = 0;
    return (
        <div>
            <div>
                <span>{count}</span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```

**Add a Memo**

```gsx
fn Counter() {
    signal count = 0;
    signal doubled = count * 2;
    return (
        <div>
            <div>
                <span>{count}</span>
                <span>× 2 =
                    <strong>{doubled}</strong>
                </span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```

**Add Effect**

```gsx
fn Counter() {
    signal count = 0;
    signal doubled = count * 2;
    effect(doubled) { value => print(value); }
    return (
        <div>
            <div>
                <span>{count}</span>
                <span>× 2 =
                    <strong>{doubled}</strong>
                </span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```
<!-- /gandr:example -->

## Derive a value

`signal doubled = count * 2` declares a read-only value that depends on
`count`. When `count` changes, Gandr recalculates `doubled` and updates the
parts of the page that read those values. Assign to `count` and let the
derivation follow it.

Use [`untrack`](../../reference/untrack.md) when you want to seed a new value
without following future changes to its source.

## Run an effect

An [`effect`](../../reference/effect.md) runs an action after the updated DOM
is published. In **Add Effect**, the new line prints the committed doubled value.

<!-- gandr:example {"ref":"DocEffectSource"} -->
```gsx
effect(doubled) { value => print(value); }
```
<!-- /gandr:example -->

The expression in parentheses selects what the effect tracks. The block
receives the committed result. Reads inside the block do not add
dependencies, and an unchanged result does not run the block again.
See the [effect and cleanup walkthrough](/learn/examples/effect-cleanup)
for an effect that owns a subscription.

## Reads and staged writes

Event handlers stage writes. The browser publishes the source and derived
values together, updates the DOM, then runs effects. Until publication,
ordinary reads see committed values. Compound updates like `count++` build
on the queued value. See [owned values and coherent updates](text.md) for
the wider scheduling model.

Next, [share a signal through ancestor context](context.md).
