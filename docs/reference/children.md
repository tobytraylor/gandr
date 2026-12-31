---
title: "Children / Gandr"
description: "Typed GSX children, named content, optional empty slots and lexical forwarding."
eyebrow: "COMPOSITION REFERENCE"
---

# Children

Static Children also compose with the private job-free conditional owner
(`--async-view` without `--functions`). Scalar reads and callbacks retain the
caller's lexical bindings, while events belong to the receiving component's
lifetime. Removing or remounting that receiver rejects its old event generation.
This is compile-time markup expansion, not an escaping render function or
dynamic component factory. See [compiler profiles](compiler.md).

Children is a typed composition parameter for caller-supplied GSX. The parameter
named `children` receives nested markup; other Children parameters receive
markup-valued props.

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
It cannot be assigned to state, used in arithmetic or read through members.
Named Children parameters receive markup-valued attributes or a forwarded
Children binding. Scalar expressions in supplied markup work normally.

## Bindings and lifetime

Supplied expressions and handlers retain the caller's lexical bindings. Child
components are attached under the receiving component's output hierarchy and
use the existing lifetime rules. Forwarding does not instantiate another copy
of the supplied children. In async-view, eligible work uses the existing eager
scheduler; wrapper disposal retires its descendants and rejects stale work.
Existing Show, Loading, Errored and Reveal restrictions remain in force; slots
do not relax their required child shapes. [Matched route layouts](../learn/building/layouts.md)
use the same Children placement contract.

## Named and optional content

Declare additional Children parameters for named content. Supply markup as an
ordinary prop, such as `heading={<h1>Title</h1>}`, and forward an existing
Children binding with `heading={heading}`. The original tags and caller's
signal/handler bindings survive forwarding. A default of `<></>` makes a
parameter optional; other default content is rejected.

The heading's child-local button and the body's parent-local button update
independently:

<!-- gandr:example {"ref":"ExampleNamedChildrenPlayer"} -->

**`examples/reactivity/NamedChildren.gsx`**

```gsx
// Named Children parameters use ordinary typed props; nested markup remains the
// canonical body slot named children. The footer has an intentional empty default.
fn Panel(heading: Children, children: Children, footer: Children =
    <></>) {
    return (
        <section>
            <Frame heading={heading} />
            <main>{children}</main>
            <footer>{footer}</footer>
        </section>
    );
}

fn Frame(heading: Children) {
    return
    <header>{heading}</header>
    ;
}

fn Badge() {
    signal count = 0;
    return
    <button onClick={() => count++}>Badge {count}</button>
    ;
}

fn App() {
    signal clicks = 0;
    return (
        <Panel heading={
            <>
                <h1>Named heading</h1>
                <Badge />
            </>}>
            <button onClick={() => clicks++}>Nested body {clicks}</button>
        </Panel>
    );
}
```
<!-- /gandr:example -->

## Supported scope

Children parameters per component, statically known markup and forwarding are
supported by the normal compiler pipeline. Named Children parameters use
markup-valued props, while nested markup supplies the parameter named
`children`. An empty-fragment default such as `footer: Children = <></>` is
optional content. Dynamic render factories and first-class stored Children
values are not supported. The experimental collections profile rejects
Children parameters.

A named slot can be forwarded without copying it: `Frame` can declare
`heading: Children` and receive `heading={heading}` from its parent. The
forwarded handle retains the original caller bindings and must still be placed
exactly once.
Markdown layouts retain their separate static frontmatter/template contract.

Read the [guide](../learn/concepts/children.md) and the
[source-only async ownership example](../../examples/async/Children.gsx).
