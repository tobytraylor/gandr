---
title: "Async component lifecycle / Gandr"
description: "Independent static component progress with coherent async updates."
eyebrow: "CONCEPTS"
---

# Async component lifecycle

Async child requests start when their component is reached, make progress independently, and publish together when one logical change depends on several results.

## What the user sees

Start with the plain dispatch rules in [How async requests start](async-dispatch.md).
When a query changes from Alice to Bob, the runtime starts the Bob request and
keeps the current view until a replacement is ready. If Bob arrives first, a
late Alice response cannot overwrite it. There is no owner keyword or manual
request subscription in the component source.

If a component disappears before its replacement work completes, its obsolete
work is cancelled and its late results are ignored. Current work in an
independent sibling continues. A shared input change can still require several
dependent results to become ready before the new view is published together.

## Independent and shared changes

A change confined to one panel can finish without waiting for an unrelated panel. Each panel retains its previous completed values while its replacement is pending. Updating one does not cancel the other's current requests.

A shared input change can affect several panels. Their dependent values form one logical update and become visible together once the needed results are ready. This avoids a new parent input appearing alongside a mixture of old and new results. Loading and Reveal provide the explicit display rules when first readiness or reveal order needs a visible boundary.

## A component lifecycle is different from one request

Finishing a component's initial setup does not dispose its children. Mounted
children still own their state and unfinished work. Refresh supersedes obsolete
requests; disposal retires the component and its descendants.

The generated lifecycle interface cancels work that is no longer relevant, rejects late
results and retired events, and drains cancellation commands before reusing a
function program. Retiring one child leaves its sibling usable. Parent disposal
retires both. Handles from another page owner cannot control the current one.

This first slice exposes child retirement through renderer/test interop. The separate [conditional children](conditional-children.md) slice
now provides Show-controlled mounting and DOM removal. This static lifecycle
interface still does not remove DOM by itself.
The live example demonstrates independent updates; the lifecycle fixture exercises
retirement. These are different evidence scopes.

## Failure keeps the last completed view

A failed update keeps that update group's prior values. A separate child can
still finish and publish. The diagnostic host status may therefore report a
failure while another child continues to work. It is not a Loading or Errored API.

Refresh this panel retries its result with the current input. Returned refresh
promises, error fallbacks and general recovery boundaries are outside this profile.

## Current scope

This is the existing async-view profile with static component invocations: at
most four async signals, 63 state fields and 64 component instances per page.
Initial native SSR waits for a complete view; Wasm resumes it without refetching.
No new language syntax is needed.

[Show](../../reference/show.md) supplies bounded conditional mounting with renewed
generations. General dynamic children, nested branch slots, cleanup, shared-task caching,
Loading/Errored/Reveal and streaming SSR are outside this profile. See the
[ownership reference](../../reference/ownership.md) for the lifecycle interface and
[component guide](components.md) for other supported profiles.

## First-readiness visibility

The separate [Loading profile](../../reference/loading.md) now builds on these
owners to show a static first-readiness fallback and retain ready refresh
content. A Show child may return Loading. The static-only profile described
above does not itself add boundary controls; nested readiness, Errored/Reveal
and compiled streaming output are outside this profile. See the [example](../../../examples/async/Loading.gsx).
