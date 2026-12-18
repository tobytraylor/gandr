# Conditional children

This document records the first bounded conditional-mount contract for B007,
B010, and B011. It is an authoring/runtime boundary, not a claim that the
general async component model is complete.

## Authoring contract

The canonical form is:

```gsx
<Show when={visible}>
    <Panel input={input} />
</Show>
```

`when` is a synchronous boolean selector. It may use pure expressions of
always-live synchronous fields, but it cannot depend on async work owned by the
branch. The first slice accepts one component child and at most eight
branches. A bounded nested `Show` is supported: the nested branch inherits the
parent's owner lifetime and cannot become active while its parent is hidden.
`fallback`, render-function children, arbitrary dynamic children, and dynamic
component types are not part of this contract.

## Ownership and publication

The false branch has no child owner: child expressions are not evaluated and
async work is not started. A true transition creates a fresh child lifetime,
renews its generation, and starts eligible async work. The first mount remains
absent until its values are ready and coherent.

Hiding cancels exclusive work and removes the branch's actual DOM. Results and
events from the retired generation must be rejected. Remounting resets child
source state and begins a new generation. A sibling outside `Show` remains
independently live. Complete SSR hidden/visible states resume without refetch
or DOM rewrites.

The profile retains the existing bounds: four total async signals, 63 fields,
and 64 reserved component instances. It does not add Loading/Errored/Reveal
boundaries, streaming SSR, shared-task caching, or general dynamic ownership.

The source-backed example is
[`examples/async/ConditionalChildren.gsx`](../../examples/async/ConditionalChildren.gsx),
published at `/examples/conditional-children`. The builder is scripts/build-conditional-children.py. Focused checks run with
`npm test -- --conditional-children-only`; browser publication checks run against
the reserved-port native preview. The full suite remains deferred for review.

The shape is informed by [Solid's Show reference](https://docs.solidjs.com/reference/solid-js/components-jsx/show/),
but this contract defines Gandr's own bounded async ownership behavior.

The compiler reserves inactive slots; a false branch has no live child lifetime.
The branch condition may not read any async-dependent value, including an
always-live async value. Conditional head declarations and keyed For combinations
are rejected. Manual child-disposal interop is disabled in this profile; Show
owns branch retirement. The conditional image ABI is manifest format 6,
componentOwnership 2 and the conditional-children-v1 schema marker.
Nested branches carry parent ancestry in the generated manifest. Inactive
ancestors force descendants inactive, and stale descendant events are rejected
with the retired parent generation.

## Review evidence

The bounded slice is implemented and published. Sixteen native/Wasm lifecycle
cases and their native ASan/UBSan runs, ten compiler checks, four Wasm/resumption
checks and fourteen Chromium/Firefox publication checks pass. Leak sanitizer is
disabled in this environment; this is not a leak-free claim. The full suite and
broad integration sweeps remain deferred until review agreement.

[Selected source and evidence snapshot](../../results/batches/conditional-samples-20261212T033204Z/manifest.json).
The live [example](http://localhost:5575/examples/conditional-children),
[Learn article](http://localhost:5575/docs/concepts/conditional-children) and
[Show reference](http://localhost:5575/docs/reference/show) are ready for review.

The newer [Loading profile](loading-boundaries.md) permits Loading returned by
the selected component, so a fallback can publish before that child completes.
The existing conditional-only profile remains format 6 and absence-until-ready.

## Keyed lifetime reset

The bounded extension accepts literal `keyed={true}` with a synchronous boolean
or integer `when`. A nonzero integer selects a live lifetime; changing it
retires and remounts the same reserved child subtree. Zero hides it. Omitting
keyed preserves the boolean selector behavior. Dynamic keyed props, strings,
render-function children remain unsupported. Nested Show uses unkeyed boolean branches and unkeyed ancestors within the
reserved static branch slots; keyed nested lifetimes are rejected. This is whole
subtree replay, separate from keyed list or Reveal slot membership.

The [Reveal comparison](/examples/reveal) demonstrates independent group resets.
Keyed snapshots use format 11 / ownership 7 and include validated key identities;
unkeyed profiles retain their existing formats. This direction follows
[Solid Show](https://docs.solidjs.com/reference/solid-js/components-jsx/show/);
the implementation described here is Gandr's bounded subset.
