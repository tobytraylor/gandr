---
title: "Reveal / Gandr reference"
description: "Static ordering of direct Loading slots without sequencing their work."
eyebrow: "COMPONENT REFERENCE"
---

# Reveal

Coordinate first visibility while all live slots continue executing concurrently.

## Props

- `order`: literal sequential, together or natural string; defaults to sequential.
- `collapsed`: literal boolean; defaults to false.

Use `order="together"` for one direct group release or `order="natural"` for
independent visibility. Sequential releases the ready prefix in source order.
Collapsed only affects sequential fallback tails; the other policies ignore it.
Unknown/legacy order and tail values, dynamic props and duplicate attributes
produce compiler errors. Invalid policy values and child membership point to
the authored source, including imported components.

## Membership and readiness

Children may be direct Loading boundaries, static Show slots or nested Reveal groups. A direct Show
is compiled as a fixed Loading slot; its outer boundary remains retained while
the conditional child is hidden or pending. Loading
keeps its single component/direct-boundary child and static fallback contract. Their nearest readiness scopes remain separate.
Nested Loading is not a direct member and does not delay the whole group after
its parent has first content. Synchronous slots can reveal without a waiting
flash; they allocate no task frame just for Reveal.

The first slice permits at most eight total groups, including nested groups, sixteen total Loading
boundaries, sixteen async signals, 63 fields and 64 component instances.
A group can be a Show child's output. Remount resets membership lifetimes and
first visibility; stale work/events reject. A parent [`Show when={run} keyed={true}`](show.md)
also remounts when its nonzero integer key changes. This resets the entire group;
it does not add or reorder individual slots.

## Publication, effects and refresh

The group never delays initial request dispatch. Ready hidden data does not make
its component visible or enable its events/effects. Collapsed fallback changes
are published as range changes. DOM updates precede newly visible effects.
Once visible, content stays through coherent refresh and local state is retained.
Newer unflushed writes prevent stale initial release.

Completed native SSR images, including an initially closed group, resume without
refetch or initial DOM rewriting. Pending initial images and incompatible policy
schemas reject. Ordinary Reveal uses manifest format 10. A keyed Show parent uses format 11
with keyed lifetime identities; both validate the matched schema. Neither
serializes pending sockets or provides streaming SSR.

## Pending composition

Arbitrary descendant discovery, keyed/dynamic
slot registration, nested error escalation, reactive order changes
and streaming are outside this profile. Unhandled first-readiness failures retain Loading fallback
with diagnostics; source changes or remount may recover. A handled Errored
fallback is ready output under the composition rules below. General nested
error escalation is outside this profile.

See the [actual example](../../examples/async/Reveal.gsx), [Learn guide](../learn/concepts/reveal.md)
and [Loading reference](loading.md).

## Nested composite slots

A direct nested group is one slot in its parent. Its work is eager, but ancestor
holds apply to all its content. Local sequential/together/natural order runs
within the outer permission. Sequential advances past a composite only when
all its direct member slots are fully ready, recursively. Together releases
when each direct slot is minimally ready: sequential's first slot, together's
all slots, or natural's any slot. A leaf Loading uses its nearest readiness.

Collapsed sequential tails suppress later composites and their fallbacks. The
frontier composite retains its own local fallback policy. Loading severs direct
Reveal membership for its subtree; this does not bypass its visibility guards.

Nested programs use manifest format 12 / async-view-reveal-v3 / ownership 8,
with explicit parent IDs and tagged loading/reveal members. They serialize no
new pending-work or group-readiness state. Flat formats 10/11 remain unchanged.
See the [nested example](../../examples/async/NestedReveal.gsx) and
[Learn guide](../learn/concepts/nested-reveal.md).

## Direct composition

Loading accepts a component or a direct Show/Loading/Reveal/Errored child. A handled
error counts as output only for data inside its scope; other data remains
required. Reveal can coordinate a Loading that contains Errored, and Errored
can wrap a whole Reveal. Direct Reveal members remain Loading/Show/Reveal. Error
composition has a separate format-13 profile; older profile formats remain.
One Errored, static membership and the existing bounds apply. For, nested
error escalation, rich/domain server errors and streaming remain unsupported. Existing coarse server-function failures now compose with these boundaries; see the [server-function contract](server-boundaries.md). See
[Composing async boundaries](../learn/concepts/boundary-composition.md) for the actual
examples, retry behavior and checked scope.
