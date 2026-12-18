---
title: "Glossary / Gandr"
description: "The terms used by Gandr's current signals, async profiles and native/Wasm rendering."
eyebrow: "GETTING STARTED"
---

# Gandr glossary

A small vocabulary for the language and its implemented runtime profiles.

## GSX and a component

GSX is Gandr's component source format. A component is written as a function
with markup; lowercase tags describe HTML elements and uppercase names refer
to component definitions. Current profiles support specific static or bounded
keyed forms. The general async component-output model is still being developed.
See [Components and GSX](concepts/components.md).

## Signal

A value declared with [`signal`](../reference/signal.md). It can be writable source state or a read-only
derivation, depending on its tracked inputs. Reads use the variable name.
Writes to a source are compiler-lowered; callers do not need a getter function
or separate setter API. See [signal](../reference/signal.md).

## Derived value or memo

A signal whose value is calculated from tracked inputs. It is read-only to the
author; the reactive system updates it when the inputs require new evaluation.
Derived values are a way to describe relationships instead of writing effects
that copy one piece of state into another. The supported types and dependency
tracking remain profile-specific. See [Reactivity](concepts/reactivity.md).

## Let, var and an untracked read

`let` creates a binding that cannot be reassigned. `var` permits reassignment.
Neither keyword alone makes an object's contents deeply immutable or turns an
ordinary value into a reactive source. A one-shot async `let` waits where its
value is consumed; readiness is not a later reassignment of the binding.

[`untrack`](../reference/untrack.md) excludes a read from the current dependency relationship. It can seed
an independent signal from a prop without continuing to follow that prop. It
does not mean deep-copying or freezing an arbitrary object. See
[bindings](../reference/bindings.md) and [untrack](../reference/untrack.md).

## Tracked dependency

An input whose changes can require a computation to run again. The compiler
knows dependencies for its supported expressions. General branch-sensitive
runtime dependency tracking is broader work; not every possible Goose helper
or mutable reference is automatically tracked. See
[tracking limits](concepts/reactivity.md).

## Staged write and committed value

An event write first enters a pending queue. Ordinary reads still see the
committed value until publication. Compound assignments and updater targets
can accumulate queued changes without exposing partially committed state.
See [flush](../reference/flush.md).

## Flush and latest

[`flush`](../reference/flush.md) publishes eligible staged work at a defined boundary; the synchronous
trailing-block form drains when its scope finishes. It cannot make unavailable
I/O finish synchronously. [`latest`](../reference/latest.md) previews supported queued expressions
without publishing them. Their exact scope differs between compiler profiles.
See [flush](../reference/flush.md) and [latest](../reference/latest.md).

## Effect

An action associated with a tracked value. Gandr separates the value being
tracked from the untracked body that uses it. Print-only bodies run after committed DOM updates. The default profile also calls ordinary Goose support helpers and retains multiple scalar handles for explicit cleanup in reverse registration order before rerun/disposal. Equal trigger values retain resources. Async cleanup and general closures are outside that contract. See
[effect](../reference/effect.md).

## Async value and task

An async value becomes ready after its dependencies finish. Independent reached
calls can overlap; a real dependency or explicit await supplies an ordering
barrier. A task is the runtime's owned unit of work, with success, failure or
cancellation and generation-checked completion. Authors normally write async
functions rather than manual result subscriptions. See
[async dependencies](concepts/async.md).

## Owner and disposal

An owner governs the lifetime of reactive state, subscriptions and work. The
current async-view profile assigns lifetimes to static component instances.
Disjoint changes can publish independently while a shared change remains coherent.
[Static async ownership](concepts/ownership.md) is implemented; a [Show branch](../reference/show.md) supplies conditional mounting; nested
branches and general cleanup are outside this profile.

Disposal ends a lifetime: it stops further publication, detaches supported
bindings and retires exclusively owned work. An old completion cannot become a
valid update merely because its storage slot was reused. An owner is not the
same thing as a Goose memory arena. See
[Ownership and memory](concepts/ownership.md).

## Key and generation

A key identifies an item within its collection so compatible rows can retain
their local state and DOM during reordering. It is not a globally unique
component name. A generation distinguishes separate uses of a slot or lifetime,
allowing stale events and results to be rejected. See
[Collections and identity](concepts/collections.md).

## Coherent view

A visible set of values that belongs to a completed publication. During an
async refresh, the current bounded owner keeps its previous view until the new
sources, async results and dependent values can publish together. This avoids
showing a mixture of incompatible old and new results. General boundary-scoped
publication is outside this profile. See [async signals](../../examples/async/Signals.gsx).

## Output handle and output scope

The separate output runtime establishes a stable component identity before all
of its content is ready. A renderer can identify where later output belongs.
Its historical region terminology describes output ownership, not Goose
storage allocation. Producer frames are currently handwritten; ordinary GSX is
not lowered into this general streaming model. See
[output runtime example](../../packages/runtime/output/demo.goose).

## Stream

A sequence of occurrences over time. Repeated equal occurrences can still be
meaningful, unlike a signal update suppressed because its value is unchanged.
The owned Goose library supplies bounded operators such as delay, debounce and
zip. This is not a general language-level `Stream<T>` implementation or
automatic GSX stream wiring. See [streams](../../packages/runtime/streams/demo.goose).

## SSR and resumption

Server-side rendering produces initial HTML natively. Resumption activates the
matching browser Wasm against validated rendered state and DOM. Current tested
profiles can copy bounded pointer-free state without an initial refetch or DOM
rewrite. Native sockets, temporary addresses and unfinished continuations are
not transferred by copying that state image. See
[Rendering and resumption](building/rendering.md).

## Boundary

A supported component boundary coordinates readiness, typed failure rendering or
reveal timing. [Loading](../reference/loading.md) supplies first-readiness fallback,
[Errored](../reference/errored.md) handles typed failures and scoped reset, and
[Reveal](../reference/reveal.md) coordinates release order while work runs
concurrently. Each reference documents the supported profiles and combinations.
