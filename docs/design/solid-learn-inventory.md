# Solid Learn → Gandr coverage inventory

**Reviewed:** 2026-12-11  
**Canonical source:** [Solid 2.0 documentation](https://docs.solidjs.com/)  
**Machine-readable inventory:** [`solid-learn-inventory.json`](solid-learn-inventory.json)

This is the detailed B104 review requested before we add more feature pages. It
uses the current published Learn navigation (62 entries) rather than an older
Solid 1.x sidebar. Each row links to the canonical page and records whether a
Gandr reader can currently find an honest equivalent. “Partial” means a bounded
implementation is documented, not that the Solid contract is complete. “Adapted”
means the topic exists but the Goose/GSX spelling or execution model is
deliberately different. Missing work is a backlog reference, not an API promise.

The direct published navigation contains 64 distinct links: these 62 Learn
entries plus the separate [Solid interactive tutorial](https://docs.solidjs.com/tutorial/)
and Reference index. Neither is counted as a Learn page. The tutorial lesson
set is listed below;
the browser editor is a future playground discussion (B094), while Gandr's
source-backed examples are already available under `/examples`. Migration pages
are retained as comparison inputs, not compatibility targets.

## Review totals

| status | count |
| --- | ---: |
| Supported | 0 |
| Partial | 27 |
| Adapted | 7 |
| Missing | 18 |
| Deferred | 0 |
| Needs decision | 6 |
| Not applicable (comparison only) | 4 |
| **Learn entries reviewed** | **62** |

There are currently no rows marked fully `supported`: every existing Gandr page
is either a bounded slice, an intentional Goose adaptation, or still has a
documented limitation. This is intentional and prevents the coverage page from
turning a demo into a Solid-2.0 parity claim.

The overview has a body review; the other 61 Learn entries are marked
`navigation-and-title`. The inventory verifies published navigation, canonical
URLs and titles, without claiming a full body-by-body review. The JSON records
the source URL and concrete
feature, documentation and acceptance follow-up for every row. Indexed tutorial
lessons have the same deliberately limited evidence boundary.

## Tutorial lessons (separate from Learn)

The direct tutorial source, [`build/b104/solid-tutorial.html`](../../../build/b104/solid-tutorial.html),
contains **35 lessons in six groups**. The JSON records every option's exact
slug, status, Gandr target, backlog, evidence source and acceptance follow-up.

| Group | Lessons (canonical `/tutorial/{slug}`) | Coverage summary |
| --- | --- | --- |
| 1. Introduction | `welcome`, `components`, `signals`, `derived-values`, `memos`, `writable-state` | Goose/GSX starter and signals are adapted; memo/store-like writable state remains incomplete. |
| 2. Components | `props`, `events`, `classes`, `show`, `lists`, `positional-lists`, `forwarding-props`, `children`, `context`, `dynamic`, `portal` | Props/events/styles/keyed rows have bounded slices; dynamic children, context, conditional flow and portals remain. |
| 3. Stores | `stores`, `projections` | Draft updates exist; projections and general field-level stores remain. |
| 4. Async | `async-memos`, `loading`, `pending`, `dependent-data`, `async-errors`, `streams`, `reveal`, `lazy` | Bounded async functions/signals and streams exist; boundaries, recovery, lazy splitting and general ownership remain. |
| 5. Mutations | `actions`, `optimistic-state`, `optimistic-stores`, `until` | No canonical mutation/optimistic API yet. |
| 6. Effects and the DOM | `effects`, `lifetime`, `directives`, `batching` | Effects and flush/batching are bounded; cleanup and reusable DOM behavior remain. |

The selector is the direct source of truth for current lesson navigation, not a
search index. Lesson bodies have not yet been reviewed one by one. Gandr should
teach equivalent Goose/GSX forms rather than reproduce JSX, accessors or
JavaScript helper APIs verbatim. Browser editing, Solve/Reset and in-browser
compilation remain deferred under B094.

## Getting started and concepts

| Solid page | Gandr status | Gandr material | Work still needed |
| --- | --- | --- | --- |
| [Overview](https://docs.solidjs.com/) | adapted | `/docs`; `/docs/learning-path`; `/examples/starter` | Goose/GSX reading order and goals |
| [Glossary](https://docs.solidjs.com/glossary/) | adapted | `/docs/glossary`; `/docs/learning-path` | B104: published terminology and learning-path review |
| [Quick start](https://docs.solidjs.com/getting-started/quick-start/) | partial | `/docs/quick-start`; starter | B082/B093: clean install, create, check and supported shapes |
| [Project shapes](https://docs.solidjs.com/getting-started/project-shapes/) | missing | `/docs/project-structure` | B082/B093: native, page-Wasm and static shapes |
| [Manual setup](https://docs.solidjs.com/getting-started/manual-setup/) | partial | `/docs/goose`; Goose basics | B082: prerequisites and release workflow |
| [Reactivity](https://docs.solidjs.com/concepts/reactivity/) | adapted | `/docs/concepts/reactivity`; `/examples` | B002/B006/B008: dynamic graph, cleanup and richer effects |
| [Components and JSX](https://docs.solidjs.com/concepts/components-and-jsx/) | partial | `/docs/concepts/components`; static components | B007/B011/B054: dynamic children, context and compiler streaming |
| [Stores](https://docs.solidjs.com/concepts/stores/) | partial | `/docs/concepts/stores`; stores | B009/B010/B013: general field tracking and nested stores |
| [Async reactivity](https://docs.solidjs.com/concepts/async-reactivity/) | partial | `/docs/concepts/async`; async signals | B004/B005/B007: ownership, status and recovery |
| [Boundaries](https://docs.solidjs.com/concepts/boundaries/) | partial | `/docs/concepts/loading`, `/examples/loading` | B005/B007/B020: nested Loading works; richer fallback/reset APIs, Errored/Reveal and streaming remain |
| [Mutations](https://docs.solidjs.com/concepts/mutations/) | missing | server-function example | B105/B016/B052: action, optimistic and rollback contract |
| [Rendering and SSR](https://docs.solidjs.com/concepts/rendering-and-ssr/) | partial | `/docs/building/rendering`; output | B019/B020/B026: compiler-generated streaming and handoff |

## Building apps and server functions

| Solid page | Gandr status | Gandr material | Work still needed |
| --- | --- | --- | --- |
| [App structure](https://docs.solidjs.com/building-apps/app-structure/) | partial | `/docs/project-structure`; starter | B082/B099: imports, packages and scaffolding |
| [Styling and assets](https://docs.solidjs.com/building-apps/styling-and-assets/) | partial | `/docs/building/styling`; Todo | B092: component scope and accessible primitives |
| [Head and metadata](https://docs.solidjs.com/building-apps/head-and-metadata/) | partial | `/docs/building/metadata`; Markdown | B060: reactive ownership/disposal |
| [Server functions](https://docs.solidjs.com/building-apps/server-functions/) | partial | `/docs/building/server-functions`; server-functions | B016/B023: production transport, auth and rich codecs |
| [Reads, streams and live data](https://docs.solidjs.com/building-apps/server-functions/reads-and-live-data/) | missing | streams library only | B025/B034/B047: DB ownership, live reads and resumable streams |
| [Arguments and security](https://docs.solidjs.com/building-apps/server-functions/arguments-and-security/) | partial | server-functions | B016/B083: auth/context and validation |
| [Mutations and responses](https://docs.solidjs.com/building-apps/server-functions/mutations-and-responses/) | missing | — | B105/B016: canonical mutation/error response |
| [Metadata and transport](https://docs.solidjs.com/building-apps/server-functions/metadata-and-transport/) | partial | server-functions | B016/B023: general metadata and adapters |
| [Progressive enhancement](https://docs.solidjs.com/building-apps/server-functions/progressive-enhancement/) | missing | — | B016/B021: no-JS action fallback and replay |
| [Streaming AI responses](https://docs.solidjs.com/building-apps/server-functions/streaming-ai-responses/) | needs-decision | — | B047/B020/B105: Evaluate after general output streams, backpressure and server mutations; no AI-specific API should be copied prematurely. |
| [Durable generation](https://docs.solidjs.com/building-apps/server-functions/durable-generation/) | needs-decision | — | B105/B027: Requires deployment, persistence and resumable job contracts not in the developer preview. |
| [Sessions and auth](https://docs.solidjs.com/building-apps/sessions-and-auth/) | missing | — | B083: session/auth context |
| [Environment](https://docs.solidjs.com/building-apps/environment/) | missing | — | B027/B099: host boundaries and configuration |
| [Middleware and API routes](https://docs.solidjs.com/building-apps/middleware-and-api-routes/) | missing | — | B023/B027: middleware and API contracts |
| [Deployment](https://docs.solidjs.com/building-apps/deployment/) | missing | — | B027: Cloudflare, server-Wasm and native adapters |

## Routing

| Solid page | Gandr status | Gandr material | Work still needed |
| --- | --- | --- | --- |
| [Routing overview](https://docs.solidjs.com/routing/overview/) | partial | `/docs/routing`; Markdown | B017: dynamic params, navigation and query state |
| [Solid Router](https://docs.solidjs.com/routing/solid-router/) | adapted | `/docs/routing` | B017: Goose-owned router, not Solid API compatibility |
| [Setup](https://docs.solidjs.com/routing/solid-router/setup/) | missing | starter | B082/B017: router in supported starter |
| [Route definitions](https://docs.solidjs.com/routing/solid-router/route-definitions/) | partial | `/docs/reference/routing`; Markdown | B017: typed dynamic definitions/loaders |
| [Nested routes and layouts](https://docs.solidjs.com/routing/solid-router/nested-routes/) | partial | routing reference; Markdown | B011/B017/B098: async GSX layouts/runtime navigation |
| [Navigation and typed paths](https://docs.solidjs.com/routing/solid-router/navigation/) | missing | — | B017: typed paths/search/history/client navigation |
| [Data loading and mutations](https://docs.solidjs.com/routing/solid-router/data/) | missing | — | B017/B025/B105: loaders, cache identity and invalidation |
| [Server rendering and hydration](https://docs.solidjs.com/routing/solid-router/server-rendering/) | partial | rendering; output | B019/B020: router-aware streaming/resumption |
| [TanStack Router](https://docs.solidjs.com/routing/tanstack/) | needs-decision | Leptos comparison | B017: Use as a routing/type-safety reference; decide whether Gandr needs a separate router integration. |
| [Integrate a router](https://docs.solidjs.com/routing/integrate-a-router/) | needs-decision | — | B017/B027: Only relevant after the canonical Gandr router and deployment adapters are defined. |

## Guides

| Solid page | Gandr status | Gandr material | Work still needed |
| --- | --- | --- | --- |
| [Thinking in Solid](https://docs.solidjs.com/guides/thinking-in-solid/) | missing | reactivity | B104: Gandr-native mental model |
| [Avoid unnecessary effects](https://docs.solidjs.com/guides/avoid-unnecessary-effects/) | partial | reactivity | B008: cleanup and general effect actions |
| [Custom primitives](https://docs.solidjs.com/guides/custom-primitives/) | missing | — | B006/B008/B047: primitive/stream extension model |
| [State management](https://docs.solidjs.com/guides/state-management/) | partial | stores | B009/B013/B025: context, caches and server state |
| [Forms](https://docs.solidjs.com/guides/forms/) | partial | checkboxes | B012/B021/B105: inputs, validation and submissions |
| [Lists](https://docs.solidjs.com/guides/lists/) | partial | collections; keyed | B009/B010: general tracking and dynamic children |
| [Data fetching patterns](https://docs.solidjs.com/guides/data-fetching-patterns/) | partial | async | B004/B005/B025: cache/loading/error/mutation patterns |
| [Protected routes](https://docs.solidjs.com/guides/protected-routes/) | missing | — | B083/B017: auth and route guards |
| [SSR-safe code](https://docs.solidjs.com/guides/ssr-safe-code/) | partial | rendering | B019/B027: host capability diagnostics |
| [Choose a rendering mode](https://docs.solidjs.com/guides/choose-a-rendering-mode/) | partial | rendering | B020/B027/B100: full SSR/SSG/static-host choices |
| [Debugging reactivity](https://docs.solidjs.com/guides/debugging-reactivity/) | partial | development; diagnostics | B084: graph inspection and complete linting |
| [Performance](https://docs.solidjs.com/guides/performance/) | partial | `/benchmarks`; keyed | B076/B078: broader methodology and updates |
| [TypeScript](https://docs.solidjs.com/guides/typescript/) | adapted | Goose basics; diagnostics | B084/B104: document Goose types and agent-oriented feedback; no TypeScript compatibility layer |
| [Integrate non-Solid code](https://docs.solidjs.com/guides/integrate-non-solid-code/) | partial | bindings | B080: general FFI and lifecycle adapters |
| [Testing](https://docs.solidjs.com/guides/testing/) | partial | testing; documentation | B001/B084: app/component test APIs and browser assertions |
| [Observability](https://docs.solidjs.com/guides/observability/) | missing | — | B084/B027: traces, metrics and error hooks |
| [Build an observability adapter](https://docs.solidjs.com/guides/observability-adapters/) | needs-decision | — | B084/B027: Adapter API depends on the observability contract and deployment targets. |
| [Solid for AI tools](https://docs.solidjs.com/guides/ai-tools/) | adapted | development; diagnostics | B084/B104: explicit AI authoring guide/rules block |
| [Chat state for the AI SDK](https://docs.solidjs.com/guides/ai-sdk-chat/) | needs-decision | — | B025/B105: Evaluate a vendor-neutral chat/streaming application example after server-state, stream and mutation contracts; no third-party SDK dependency has been selected. |

## Migration and comparison pages

These are useful for explaining choices to people arriving from JavaScript
frameworks, but they are not missing compatibility features.

| Solid page | Status | Gandr treatment |
| --- | --- | --- |
| [From Solid 1.x](https://docs.solidjs.com/migration/from-solid-1/) | not-applicable | Conceptual comparison only; no old API aliases |
| [Data fetching from Solid 1](https://docs.solidjs.com/migration/data-fetching-from-solid-1/) | adapted | Explain Solid 2 guidance using Gandr async signals (B004/B005) |
| [From SolidStart](https://docs.solidjs.com/migration/from-solid-start/) | not-applicable | Compare deployment concepts (B027/B100) |
| [From Solid Router 0.x/1.x](https://docs.solidjs.com/migration/from-solid-router/) | not-applicable | Gandr routing conventions when B017 lands |
| [From Solid Meta 0.x](https://docs.solidjs.com/migration/from-solid-meta/) | not-applicable | Static Title/Meta comparison (B060) |
| [From React](https://docs.solidjs.com/migration/from-react/) | missing | Future conceptual guide; component examples | B104: explain React-to-Gandr mental-model differences; no React syntax/runtime compatibility |

## Evidence boundaries and next review

This review compared the direct published navigation (`build/b104/solid-learn-links.json`)
with the inventory: all 62 Learn URLs match exactly after trailing-slash
normalization. The two additional navigation links are Tutorial and Reference,
which are intentionally tracked separately. The JSON is the deterministic
source of truth for all 62 classifications. It
does not claim every nested heading, exported API, or tutorial exercise has
been reproduced. Reference APIs require a separate inventory, and external
TanStack/Leptos pages are influences rather than Solid Learn entries. Before
closing B104, review each “partial” or “missing” row together with its proposed
Gandr article, real source example and focused acceptance test. Keep the
interactive browser compiler/tutorial deferred to B094 until its isolation and
size are agreed.

The Loading tutorial mapping now points to the first bounded Learn/example
increment. This is not the complete editor-driven tutorial or full boundary API.

Nested readiness follow-up: `/examples/nested-loading` is a second actual-source preview under the Loading guide, with both completion orders and eager nested starts. The overall boundaries topic remains partial; typed failure/recovery, Errored/Reveal and streaming are not supplied.
