---
title: "Children and slots / Gandr"
description: "Pass nested GSX through typed components while preserving signals and ownership."
eyebrow: "CONCEPTS"
---

# Children and slots

A Children parameter lets a component wrap content supplied by its caller.

## Wrap content

Declare `children: Children` in the receiving component. Supply its content as
nested GSX, then place it with `{children}`. The slot adds no HTML wrapper; the
component's own elements determine the structure.

<!-- gandr:example {"ref":"ExampleChildrenPlayer"} -->

**`examples/reactivity/Children.gsx`**

```gsx
fn Frame(children: Children) {
    return (
        <section>{children}</section>
    );
}

fn Forward(children: Children) {
    return (
        <Frame>{children}</Frame>
    );
}

fn Counter(seed: i64) {
    signal local = untrack(seed);
    return <>
        <p>Child: {local}</p>
        <button onClick={() => local++}>Increment child</button>
    </>;
}

fn App() {
    signal count = 0;
    return (
        <Forward>
            <Frame>
                <p>Parent: {count}</p>
                <button onClick={() => count++}>Increment parent</button>
                <Counter seed={10} />
            </Frame>
        </Forward>
    );
}
```
<!-- /gandr:example -->

`Forward` passes the slot to `Frame`. The nested `Frame` demonstrates that the
same wrapper can be used again in supplied content. Each wrapper invocation
has its own slot.

## Keep the caller's bindings

The parent paragraph and Increment parent button use `App`'s `count`, even
though `Frame` places them. The slot does not change their lexical bindings.
`Counter` is a separate child instance: increment it, then increment the parent.
Its local value stays intact. Typed synchronous owner handlers also retain
their original owner when used in supplied children.

## Attach once

A required slot must be placed exactly once or forwarded to a component that
places it. The compiler rejects dropped and duplicate placements. To render two
independent copies, write two component invocations. An explicit empty fragment
can supply an intentionally empty slot.

## Async children

In the async-view profile, supplied components use the existing component and
task owners. Wrappers do not add an await barrier. Eligible sibling requests
are dispatched before their results complete; actual inputs and the existing
admission limits still govern when work can start.

<!-- gandr:example {"ref":"ExampleAsyncChildrenSource"} -->
```gsx
fn Frame(children: Children) {
    return (
        <section>{children}</section>
    );
}

fn Forward(children: Children) {
    return (
        <Frame>{children}</Frame>
    );
}

fn Panel(input: i64) {
    signal local = 1;
    signal result = loadPair(input + local);
    return <>
        <p>{result}</p>
        <button onClick={() => local++}>Update panel</button>
    </>;
}

fn App() {
    signal shared = 2;
    return (
        <main>
            <Forward>
                <Panel input={shared} />
                <Panel input={shared} />
            </Forward>
            <Panel input={shared} />
            <button onClick={() => shared++}>Update all</button>
        </main>
    );
}
```
<!-- /gandr:example -->

This second source has native/Wasm runtime checks rather than a live preview.
They verify eager requests, independent wrapped updates and cancellation of
wrapped descendants when the receiving wrapper is disposed. The outside sibling
remains usable. Native SSR in this profile still waits for a completed image;
children slots do not introduce streaming HTTP rendering.

## Scope

This slice expands known component structure at compile time and uses existing
runtime lifetimes. It does not store arbitrary Children values in signals or
return them from helpers. There is one required slot per component; named and
optional slots, render factories and persistent layout state across navigation
are unsupported. [Matched GSX route layouts](../building/layouts.md) use this
same Children contract. The experimental collection compiler rejects Children parameters.

See the [Children reference](../../reference/children.md) for placement rules.
