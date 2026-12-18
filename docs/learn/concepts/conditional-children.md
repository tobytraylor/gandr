---
title: "Conditional async children / Gandr"
description: "Mount a bounded async component branch only when its synchronous condition is true."
eyebrow: "CONCEPTS"
---

# Conditional async children

A Show branch is an owned lifetime: it starts work when it mounts, and stops work when it is hidden.

## A branch is a component lifetime

Use the first conditional slice with the canonical form:

```gsx
<Show when={visible}>
    <Panel input={input} />
</Show>
```

`when` is a synchronous boolean selector. It may be a pure expression of
always-live synchronous fields, but it cannot depend on the async work inside
the branch. The first profile accepts exactly one component child and up to
eight non-nested conditional branches in a page.

When `visible` is false, Gandr does not create `Panel`, start `loadPair`, or
evaluate the child expressions. When it becomes true, the branch receives a
new lifetime and its async values must be ready and coherent before the child
is inserted. The first mount therefore remains absent while its work is
pending.

## Hiding and showing again

Hiding the branch cancels its exclusively owned work and removes its rendered
DOM between the branch's anchors. Late results and events from that lifetime
are rejected. Showing it again creates a fresh generation: local signals reset
to their declarations and the async work starts again. The always-live sibling
in the [conditional children example](../../../examples/async/ConditionalChildren.gsx) keeps
its own state throughout.

This is deliberately a small, predictable primitive. There is no fallback or
render-function child, dynamic component type, Loading/Errored/Reveal boundary,
or streaming response in this slice. A bounded nested [`Show`](../../reference/show.md) source example is
available in the [nested children example](../../../examples/async/NestedChildren.gsx): the
outer branch owns the inner branch, so hiding the outer branch retires the
whole subtree. General dynamic component discovery and keyed list children
remain outside this slice.

## Related references

Read the [Show reference](../../reference/show.md) for the exact authoring and
limits, and [async component ownership](ownership.md) for the
static lifetime model. The design is inspired by Solid's Show component; see
the [Solid Show reference](https://docs.solidjs.com/reference/solid-js/components-jsx/show/)
for that project's contract. Gandr's conditional ownership and async
publication rules are its own bounded design.

## Loading inside the selected child

In the newer Loading profile, the selected component may return a
[Loading boundary](../../reference/loading.md). That lets its fallback appear
while the child waits. Without Loading, the conditional profile retains the
absence-until-ready behavior above. This does not add a `fallback` prop to Show
or permit Show inside Loading. See the [Loading example](../../../examples/async/Loading.gsx).

## Keyed lifetime reset

The bounded extension accepts literal `keyed={true}` with a synchronous boolean
or integer `when`. A nonzero integer selects a live lifetime; changing it
retires and remounts the same reserved child subtree. Zero hides it. Omitting
keyed preserves the boolean selector behavior. Dynamic keyed props, strings,
render-function children and nested Show remain unsupported. This is whole
subtree replay, separate from keyed list or Reveal slot membership.

The [Reveal comparison](../../../examples/async/Reveal.gsx) demonstrates independent group resets.
Keyed snapshots use format 11 / ownership 7 and include validated key identities;
unkeyed profiles retain their existing formats. This implementation takes guidance from
[Solid Show](https://docs.solidjs.com/reference/solid-js/components-jsx/show/);
the implementation described here is Gandr's bounded subset.
