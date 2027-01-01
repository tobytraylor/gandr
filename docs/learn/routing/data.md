---
title: "Route data / Gandr"
description: "Load data in supported async components and understand the boundary with navigation-time loading."
eyebrow: "ROUTING"
---

# Route data

Load data in the matched page's components. A qualified async-view profile
starts independent requests concurrently and resumes dependent work when
its inputs are available. [Async dispatch](../concepts/async-dispatch.md)

## Reads, readiness and errors

Use [server functions](../building/server-functions.md) for typed browser calls
to native code. Choose [Loading, Errored and Reveal](../concepts/boundaries.md)
for readiness, failure and sibling visibility.

A matched native/Wasm profile can serialize a completed owner view and resume
it without refetching on load. The separate
[streaming profile](../building/streaming.md) can send ready HTML and later
fill slots. Choose the host and capabilities used by the example you follow.
[Rendering modes](../building/rendering.md)

## URL input and mutations

Check URL query input with the [typed query codec](../building/url-query.md).
Use [server actions](../building/server-actions.md) and
[forms](../building/forms.md) for supported writes, validation and retry.
Refresh dependent reads through the selected example's refresh policy.
Router-integrated data caches, link-intent data loading and automatic
post-mutation revalidation remain on the [roadmap](/roadmap).

## Protected routes and request boundaries

Authorize sensitive reads and writes on the server in the selected host.
Use the supported request context and private helper boundaries.
[Server-function contract](../building/server-functions.md)
