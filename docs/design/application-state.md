# Application state: one integrated framework contract

Discussion with Toby, December 10, 2026. These are requirements and recommendations,
not a claim that the current compiler implements complete application state.

Gandr should supply a coherent first-party solution for ordinary full-stack app
state. Applications should not need to invent a Redux-like coordination layer to
connect shared state, URL state, remote data and mutations. Keep the language/API
small, reusing signals, stores, ordinary async functions and owner-controlled
actions. Typed callback props describe permission to request an operation; they
do not by themselves supply shared state ownership, caching or mutation policy.

## Preserve the async direction

Solid 2.0 remains the high-level behavior reference. Its current
[migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md)
replaces `createResource` with async computations, `Loading`/`Errored` boundaries
and standalone pending/refresh facilities, with actions and optimistic state for
mutations. Do not bring back a public resource tuple or manually coordinated
loading/error flags merely to imitate a data library. `createResource` was a
Solid API, distinct from TanStack Query's APIs.

Readiness propagation and coherent publication do not alone define data identity,
freshness, sharing or mutation reconciliation. Two computations can await the
same operation correctly and still duplicate its network request. Completing a
mutation does not automatically reveal which remote queries need invalidation.
Specify those contracts explicitly under the existing backlog items.

## Coverage to design together

| State concern | Required integration | Existing work |
|---|---|---|
| Local/shared UI state | Owned writable signals/stores, derived values, cleanup and explicit typed inherited requirements | B007/B011/B013 |
| URL/navigation state | Typed parameters/search values, validated defaults, links, history, preloading and coherent navigation | B017 |
| Remote reads | Shared operation identity, parameter/context keys, request-local sharing, cache scope/freshness and refresh/invalidation | B034/B004/B016 |
| Writes/actions | Typed owner-controlled operations, pending/failure state, optimistic updates, rollback and authoritative reconciliation | B014/B052/B016 |
| SSR/resumption | Request isolation, safe transfer of eligible state, no redundant initial fetch and lifecycle/cancellation across navigation | B004/B007/B019/B020 |

The router should preload the same logical data a destination consumes, rather
than seed an unrelated second cache. Components should observe shared results
through the ordinary reactive graph. Shared work must survive cancellation of
one consumer when other consumers still need it. User/session context and
request boundaries must prevent accidental cross-user cache sharing. URL-owned
values should have one authority rather than mirrored independent writable state.
These are design requirements; exact API spelling and cache policy are open.

## Link-intent preloading — requested December 15

The router should preload a destination URL on link mouseover, with keyboard
focus supported as equivalent intent. Touch and programmatic triggers, intent
delay and default policy remain to choose. This is planned B017 behavior, not
an implemented client-navigation feature.

Keep route code/assets separate from optional destination data preloading.
Eligible reads should use the same typed parameters, request/session context,
operation identity and freshness rules that navigation consumes, avoiding a
second fetch or independent preload cache. Preloading does not change the URL,
activate visible components or run mutations/actions. Bound speculative work;
define invalidation/cancellation and let navigation recover from failed or stale
prefetches. Prove hover starts work and navigation reuses it without leaking
results between different users or destination parameters. Exact API/configuration
is open; coordinate B034 and the Goose build/configuration direction.

## TanStack references

- [Router search parameters](https://tanstack.com/router/latest/docs/guide/search-params):
  typed, validated URL state for filters, sorting and pagination with link/history
  semantics. This is likely part of the router/app-state improvement Toby recalls.
- [External data loading](https://tanstack.com/router/latest/docs/guide/external-data-loading):
  navigation/preload integration with the cache components read. Borrow the
  coordination benefit without duplicating React/Suspense-specific adapters.
- [Query](https://tanstack.com/query/v5): shared server-state cache, request
  deduplication and mutation coordination remain useful problems even when async
  readiness is native to the reactive graph.
- [DB overview](https://tanstack.com/db/latest/docs/overview): collections, live
  queries and optimistic mutations are later references. A local query engine,
  normalized entity store or offline synchronization system is not adopted here.

## Suggested acceptance scenario

Use a future issue-tracker application: URL-backed filter/page, two components
reading the same issue, a prefetched detail route and an owner action that edits
the issue. Verify one shared eligible retrieval, correct back/forward state,
coherent navigation, optimistic success and rollback, affected list/detail
reconciliation, stale-result rejection and isolated SSR requests. This scenario
is a recommendation for discussion, not authorization to start a new app during
the current external-starter batch. Existing bounded callback/task/store proofs
must not be advertised as completing it.

## URL-backed reactive values: accepted direction

Toby explicitly requests reactive reads from URL fields and writes that update
both the URL and observers. Bind to router-owned typed state; do not initialize
an independent signal and require paired synchronization effects. Exact syntax
is not selected. This is a B017 requirement, not currently implemented.

Declare types/defaults and validation for search parameters. Specify missing,
invalid, repeated, optional and unknown values plus canonical encoding. Reactive
writes and navigation must converge on one authoritative value. Group related
writes into one coherent navigation (for example change filter and reset page),
with deliberate push-versus-replace history policy and optional debounce for
rapid input. Back/forward, shared links, reload and initial SSR/resumption must
produce the same typed state without redundant fetches or feedback loops. Browser
history retains independently navigable states rather than one entry per effect.

Distinguish search state from path identifiers: changing `/users/42` normally
navigates to another typed route, while changing `?sort=name` can update the
current route state. Path changes should use validated route construction, not
arbitrary writable strings. Tests must cover both, history, malformed inputs,
atomic multi-field updates and cancelled/stale navigation. The initial route
state is request-local on the server; writable browser state cannot become a
cross-request global.
