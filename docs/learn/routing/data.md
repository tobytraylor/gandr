---
title: "Route data / Gandr"
description: "Load data in supported async components and understand the boundary with navigation-time loading."
eyebrow: "ROUTING"
---

# Route data

Routing decides which page matches a URL. Async components decide which data
that page needs. In supported async-view profiles, independent eligible calls
start without waiting for earlier unrelated results. Reads that need a result
resume when their dependencies are available.

Begin with [how async requests start](../concepts/async-dispatch.md) and
[server functions](../building/server-functions.md). A server function keeps its
native implementation behind a generated typed browser call. Its availability
does not turn every filesystem route into an async route automatically; the
selected application and host profile must support the required capabilities.

## Choose readiness and error behavior

Use the supported boundary combinations to decide what users see while data
loads, after failure, and as sibling results become ready. The
[boundaries guide](../concepts/boundaries.md) explains
[`Loading`](../../reference/loading.md),
[`Errored`](../../reference/errored.md) and
[`Reveal`](../../reference/reveal.md).

For the separate initial-streaming profile, ready HTML can be sent while slots
wait for later patches. See [streaming initial HTML](../building/streaming.md).
Completed-response async rendering and incremental streaming are distinct host
profiles; choose the one documented for the example you are building.

## URL input and mutations

Decode URL query input through the [typed query codec](../building/url-query.md)
before using it in application work. The codec reports missing, duplicate and
invalid values instead of silently treating them as valid application state.

Use [server actions](../building/server-actions.md) for the implemented mutation
path and [forms](../building/forms.md) for supported submission behavior.
Their current examples describe their actual transport, validation and retry
limits.

## Navigation-time data loading

The documentation host can warm destination Wasm on link intent. It does not
provide a general route loader, shared query cache, navigation-intent data
prefetch, automatic query revalidation or optimistic route submissions.
Those router integrations remain on the [roadmap](../../design/release-plan.md).
Do not wrap data in an effect just to imitate an API that has not been
implemented.

## Cached reads and revalidation

The URL query codec parses input; it is not a data-query cache. Gandr's owned
task outcomes and coherent async views do not provide route-wide cache keys,
sharing across navigations, cache eviction or automatic post-mutation
revalidation. A completed action does not imply that every page read reruns.
Use the refresh/retry behavior qualified by the selected example and host.

Solid's [data loading and mutations guide](https://docs.solidjs.com/routing/solid-router/data/)
connects loaders, shared reads, forms, optimistic changes and response-driven
revalidation. Gandr's corresponding router integration remains B017/B034/B014
work. In particular, a server-function endpoint is not automatically a
progressively enhanced HTML form action, and optimistic rollback or redirect
responses must not be inferred from ordinary action completion.

## Protected routes and request boundaries

Sensitive reads and mutations require server-side authorization in the chosen
host/adapter. A hidden link, layout condition or planned client leave guard is
not that boundary. Request context and private server helpers follow their
own supported [server-function contract](../building/server-functions.md).
There is no general route-level middleware, loader redirect or authorization
hook to configure in a filesystem page today.

## Server rendering and browser resumption

The native host matches the request pathname; it has no browser location object.
Static generation uses the configured discovered URLs instead of a live request.
Neither route matching nor the query codec automatically injects request input
into arbitrary page signals. Supply data only through the supported host/profile.

Matched async examples serialize a validated completed owner view for browser
resumption without an initial refetch. That guarantee is scoped to their
native/Wasm model and capabilities; it is not a router-integrated shared query
cache or a general single-flight mutation protocol. Interactive static pages
still need their matching client assets. Pure static documents need no page
Wasm. See [rendering modes](../building/rendering.md) and
[Solid's server rendering discussion](https://docs.solidjs.com/routing/solid-router/server-rendering/)
for the corresponding topic, rather than assuming their hydration mechanisms
are interchangeable.
