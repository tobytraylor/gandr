---
title: "Children / Gandr"
description: "Required typed GSX children, exact-once placement and lexical forwarding."
eyebrow: "COMPOSITION REFERENCE"
---

# Children

Children is a composition parameter for one required group of nested GSX.

## Declare and supply

Add `children: Children` to an ordinary component's parameters. Supply it with
nested markup, alongside any ordinary value or callback attributes. Place the
content with `{children}`. Forwarding uses the same nested-markup form.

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

A self-closing invocation does not supply required children. Use an explicit
empty fragment inside the invocation when empty content is intentional. A
component without a Children parameter rejects nested content.

## Placement and values

The compiler requires exactly one placement, including placement reached through
forwarding wrappers. Dropping a required slot or inserting the same slot twice
is an error. Children is not an HTML string, scalar signal or render callback.
It cannot be assigned to state, used in arithmetic, read through members or
passed through an attribute. Scalar expressions in supplied markup still work
normally.

## Bindings and lifetime

Supplied expressions and handlers retain the caller's lexical bindings. Child
components are attached under the receiving component's output hierarchy and
use the existing lifetime rules. Forwarding does not instantiate another copy
of the supplied children. In async-view, eligible work uses the existing eager
scheduler; wrapper disposal retires its descendants and rejects stale work.
Existing Show, Loading, Errored and Reveal restrictions remain in force; slots
do not relax their required child shapes. [Matched route layouts](../learn/building/layouts.md)
use the same Children placement contract.

## Supported scope

One required Children parameter per component, statically known markup and
forwarding are supported by the normal compiler pipeline. Dynamic render
factories, named/optional slots and first-class stored Children values are not
supported. The experimental collections profile rejects Children parameters.
Markdown layouts retain their separate static frontmatter/template contract.

Read the [guide](../learn/concepts/children.md) and the
[source-only async ownership example](../../examples/async/Children.gsx).
