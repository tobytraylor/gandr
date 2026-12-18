---
title: "Ownership / Gandr reference"
description: "The bounded static async component lifetime and publication contract."
eyebrow: "COMPONENT REFERENCE"
---

# Static async ownership

Compiler-assigned instance lifetimes; publication follows logical changes and dependencies.

## Authoring

Use ordinary GSX component functions, signal declarations, async functions and
refresh(target). Each static invocation has a distinct lifetime. No additional
owner declaration or manual task-subscription syntax is introduced.

The actual source is [IndependentChildren.gsx](../../examples/async/IndependentChildren.gsx).
Its async functions are supplied from examples/async/Parallel.gsx and its host
capability adapter is ordinary Goose. The repository builder is
scripts/build-independent-children.py. It uses the existing --async-view compiler
profile and emits matched native model, task, owner and browser modules.

## Publication

A flush collects its source writes and explicit refreshes into one update group.
The compiler computes conservative transitive field dependencies. An overlapping
pending group merges with that group; disjoint groups can complete independently.

Each group publishes its sources, async results and memos together. Ordinary
reads remain committed while work is pending. Newer unflushed writes block an
obsolete publication. DOM writes precede effects. Initial rendering is one
completed page transaction, not a stream of partial component HTML.

## Lifetime interface

The generated Goose owner module exposes child(owner, instance) for an opaque
component_scopes::Handle containing tree identity, slot and generation.
stage_scoped(owner, event, handle) rejects a different owner, wrong event owner
or retired handle. dispose_child(owner, handle) retires the selected static
subtree. dispose(owner) retires the root and descendants.

These are renderer/test interfaces, not GSX authoring instructions. Browser
interop additionally exposes component_generation(index) and
dispose_child(index, generation) for its current module instance. Default static
event dispatch checks that its component is still live. These static lifecycle exports do not allocate or reuse arbitrary dynamic mount slots.

Retirement is idempotent: another retirement request is rejected. The slot remains
retired until that page owner ends; this slice does not reuse or remount it.
Task tickets retain canonical task-scope identity and generation checks. A
cancelled program drains its host commands before replacement.

## Failure and completion

Completed child setup does not end its mounted lifetime. A failed or timed-out
update retains its previous values; independent update groups may still publish.
The global host diagnostic status reports the failure until that group recovers
or retires. It is not a per-child error boundary or a settled retry promise.

The current example starts exclusive requests for each invocation. No retrieval
is shared between consumers, so this slice does not establish shared-task cache
retention or reference counting.

## Limits and validation

Four total async signals, 63 fields and 64 static component instances remain
explicit bounds. Parentage comes from static expansion; field layout remains
bounded and flat. The manifest records componentOwnership version 1 and parent
indices; the schema hash includes the ownership contract marker so older images
are rejected. Child lifetimes themselves are recreated from a complete SSR image;
pending work and retired lifetimes are not resumable state.

Retirement stops future computation, publication and events for that subtree.
It does not remove its DOM. For compiler-controlled mount/removal and renewed
conditional slots, use the separate [Show slice](show.md). General
dynamic lists, nested conditional slots and cleanup,
Loading/Errored/Reveal and compiled output streams are not supplied.

Focused tests compile the actual source, compare native/Wasm lifecycle traces,
exercise sanitized native frames and hold browser responses to check independent
versus coherent publication. Full-project testing is deferred for review.

## First-readiness visibility

The separate [Loading profile](loading.md) now builds on these
owners to show a static first-readiness fallback and retain ready refresh
content. A Show child may return Loading. The static-only profile described
above does not itself add boundary controls; nested readiness, Errored/Reveal
and compiled streaming output are outside this profile. See the [example](../../examples/async/Loading.gsx).
