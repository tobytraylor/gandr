---
title: "Show / Gandr reference"
description: "The bounded conditional component primitive for async GSX children."
eyebrow: "COMPONENT REFERENCE"
---

# Show

Select one component branch with a synchronous boolean signal.

The private job-free form uses `--async-view` without `--functions`; it owns
synchronous scalar children without task programs. Print effects and selected
support-module helpers/cleanup are available in that slice. Its state and
lifetime rules are shared with the conditional owner below, while async work,
Loading/Errored/Reveal, refs and lifecycle hooks remain separate. See
[compiler profiles](compiler.md) for the explicit inputs.

## Syntax

```gsx
<Show when={condition}>
    <Panel input={input} />
</Show>
```

`condition` must be a boolean value derived from synchronous, always-live
fields. Pure expressions are allowed. The branch contains exactly one
component child. The base profile allows up to eight non-nested `Show` branches;
the separate bounded nested-ownership slice also accepts a statically known
`Show` inside that child.

When a selector or `keyed` value is invalid, the compiler points to the
authored expression, including inside a component loaded through a dotted
import.

The profile does not accept `fallback`, render-function
children, or arbitrary dynamic component types. It also does
not provide Loading, Errored, Reveal, or streaming controls.

## Lifecycle

When the condition is false, the child owner does not exist: child expressions
are not evaluated and its async requests do not start. On a false-to-true
transition, the compiler creates a new child lifetime and starts its eligible
async work. The first DOM is retained absent until that child is ready and its
dependent values can be published coherently.

When the condition becomes false, exclusively owned work is cancelled and the
branch's actual DOM is removed. The old generation cannot publish a result or
handle an event after disposal. A later true transition remounts the child
with fresh source state and a new generation.

Complete SSR output may start either hidden or visible and resumes that state
without refetching or rewriting already committed DOM. The current profile
supports four total async signals, 63 fields, and 64 reserved component
instances per page.

See the [conditional children example](../../examples/async/ConditionalChildren.gsx), the
[nested children example](../../examples/async/NestedChildren.gsx), and
[conditional async children](../learn/concepts/conditional-children.md) guide. The
shape is inspired by [Solid's Show reference](https://docs.solidjs.com/reference/solid-js/components-jsx/show/);
that link is the source of the analogous reference concept, not copied text.

Focused compiler, native/Wasm, ASan/UBSan and Chromium/Firefox checks pass.
The full suite remains deferred for review.

The compiler reserves inactive slots; a false branch has no live child lifetime.
The branch condition may not read any async-dependent value, including an
always-live async value. Conditional head declarations and keyed For combinations
are rejected. Manual child-disposal interop is disabled in this profile; Show
owns branch retirement. The conditional image ABI is manifest format 6,
componentOwnership 2 and the conditional-children-v1 schema marker.

## Loading inside the selected child

In the newer Loading profile, the selected component may return a
[Loading boundary](loading.md). That lets its fallback appear
while the child waits. Without Loading, the conditional profile retains the
absence-until-ready behavior above. This does not add a `fallback` prop to Show
or permit Show inside Loading. See the [Loading example](../../examples/async/Loading.gsx).

## Keyed lifetime reset

The bounded extension accepts literal `keyed={true}` with a synchronous boolean
or integer `when`. A nonzero integer selects a live lifetime; changing it
retires and remounts the same reserved child subtree. Zero hides it. Omitting
keyed preserves the boolean selector behavior. Dynamic keyed props, strings,
render-function children and nested Show remain unsupported. This is whole
subtree replay, separate from keyed list or Reveal slot membership.

The [Reveal comparison](../../examples/async/Reveal.gsx) demonstrates independent group resets.
Keyed snapshots use format 11 / ownership 7 and include validated key identities;
unkeyed profiles retain their existing formats. This implementation takes guidance from
[Solid Show](https://docs.solidjs.com/reference/solid-js/components-jsx/show/);
the implementation described here is Gandr's bounded subset.
