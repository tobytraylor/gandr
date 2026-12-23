---
title: "Errored / Gandr reference"
description: "Typed fallbacks and scoped retry for static async subtrees."
eyebrow: "COMPONENT REFERENCE"
---

# Errored

Replace a failed async subtree with a safe, typed fallback and recover through a generation-checked reset.

## Syntax

```gsx
<Errored fallback={Failure}>
    <Panel input={input} />
</Errored>
```

The named fallback must have exactly these parameters:

```gsx
fn Failure(error: FailureInfo, reset: fn()) { ... }
```

`FailureInfo` exposes only `category`, `code` and a bounded safe `message`.
The `reset` capability belongs to the current component lifetime and attempt.

## State transitions

| State | Rendered result |
| --- | --- |
| First attempt pending | The child or its [`Loading`](loading.md) fallback |
| Refresh pending | Previously committed child content |
| Failure | The `Failure` subtree |
| Retry pending | The `Failure` subtree |
| Successful retry | Newly committed child content |

Retry starts fresh owned task frames. A failed retry creates a fresh fallback generation. A stale completion or reset capability
is rejected. The completed failure image contains only the safe projection and
can resume without refetch; a retry or changed input starts new work.

## Conditional child retirement

A direct [`Show`](show.md) child may hide and reopen within the same page owner. When its
retirement removes every field owned by the failed Error boundary, the current
failure latch and retry generation are retired. Error metadata publishes with
the selector change, so a committed hidden branch has no stale fallback. Reopening
starts fresh work; stale completion and reset handles cannot revive the old child.
Retiring only part of a wider boundary conservatively preserves that boundary's
failure, and unrelated sibling errors remain unchanged.

See the [source-backed example](/learn/examples/show-errored).

## Restrictions

The bounded profile supports up to eight static `Errored` boundaries. Each wraps
one component or direct Show/Loading/Reveal/Errored child and names a pure fallback.
[`For`](for.md) anywhere on that page, fallback declarations/effects/async work,
arbitrary fallback components and non-reset handlers are rejected.
Loading and Errored can nest in either direction. Failures go to their nearest
error owner; sibling failure records and retries remain independent.

This is not a general exception system or a rich server-error transport. The
internal `q::Error` remains private; cancellation and disposal do not become
displayed failures.

See the [concept guide](../learn/concepts/errored.md), the
[live example](../../examples/async/Errored.gsx), and the related
[Loading reference](loading.md).

## Direct composition

Loading accepts a component or a direct Show/Loading/Reveal/Errored child. A handled
error counts as output only for data inside its scope; other data remains
required. Reveal can coordinate a Loading that contains Errored, and Errored
can wrap a whole Reveal. Direct Reveal members remain Loading/Show/Reveal. Error
composition has a separate format-13 profile; older profile formats remain.
Up to eight Errored scopes, static membership and existing bounds apply. For,
fallback-thrown escalation, rich/domain errors and streaming remain unsupported. Existing coarse server-function failures now compose with these boundaries; see the [server-function contract](server-boundaries.md). See
[Composing async boundaries](../learn/concepts/boundary-composition.md) for the actual
examples, retry behavior and checked scope.

## Nested reset and input changes

A failure replaces the nearest guarded subtree. An ancestor-owned failure hides
its descendants and advances their fallback generations. Hidden, stale,
disposed and duplicate in-flight retry actions reject.

Input changes invalidate dependencies. A parent input change preserves an
independent child error. Explicit parent reset retries failed or unfinished
work in the guarded subtree. The previous fallback remains until fresh readiness
or a newly handled child failure permits recovery. Retained local state survives.

Multi-boundary pages use manifest format16 / `async-view-errored-v2`, ownership10
and a schema distinct from single-boundary pages. Completed success/error images
validate before activation. Nested error/RPC composition is not validated;
existing single-error server profiles retain their contracts.
See the [nested recovery guide](../learn/concepts/nested-errored.md) and
[live example](../../examples/async/NestedErrored.gsx).
