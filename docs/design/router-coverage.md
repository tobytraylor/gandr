# Router documentation and capability coverage — December20

This audit follows the current Solid2 documentation's progression. Its outline
informs Gandr's own documentation; the implementation and examples remain
Gandr's. Neither the outline nor a code sample in this review constitutes a
runtime capability.

Primary references reviewed:

- [Solid Router introduction](https://docs.solidjs.com/routing/solid-router)
- [Setup](https://docs.solidjs.com/routing/solid-router/setup)
- [Route definitions](https://docs.solidjs.com/routing/solid-router/route-definitions)
- [Nested routes](https://docs.solidjs.com/routing/solid-router/nested-routes)
- [Navigation](https://docs.solidjs.com/routing/solid-router/navigation)
- [Data loading](https://docs.solidjs.com/routing/solid-router/data)
- [TanStack type safety](https://tanstack.com/router/latest/docs/guide/type-safety)

Awesome Goose and Goose Index were checked before this review. Gandr already
adopts the pinned goose-url/goose-text source for typed query parsing. Reuse
those libraries and canonical filesystem discovery; no reviewed directory entry
establishes a replacement for Gandr's compiler-generated route/layout/state
contract. This audit does not authorize another router implementation.

## Coverage and remaining work

| Use case | Gandr state and evidence | Remaining gate |
| --- | --- | --- |
| Create a router application | Installed `filesystem-site` template and executable `build.goose`; external application build/export checks | B082 broader host/platform qualification |
| Routes configured in code | No public code-defined route tree | B351; unify with canonical filesystem route metadata |
| Static route definitions | Descriptive files, named indexes, pathless groups, collision diagnostics; `packages/compiler/routes.goose` | B017 dynamic matching |
| Dynamic, optional and catch-all paths | Rejected rather than treated as literal page names | B017 typed parameters and validation |
| Route filters and typed match metadata | No public matcher/filter contract | B017, B348; validate native/browser/SSG equivalence |
| Nested layouts | Matching sibling GSX files, exact-once Children, Markdown frontmatter; `tests/routes.py`, actual route-layout example | B017 persistent navigation lifetimes |
| Pathless grouping | Parenthesized directories organize URL discovery | Distinguish grouping from a runtime layout component |
| Lazy sections and code splitting | Page-specific Wasm; no public lazy route-tree API | B018, shared multi-route bundle research |
| Anchor navigation | Ordinary anchors work for native and static pages | B348 build-time literal destination validation |
| Imperative navigation, replace/relative/scroll/state | No general public application navigation API | B017; align with active route state and browser history |
| Active and pending route state | Active links and retained navigation in the documentation host only | B017 generic route bindings and transitions |
| Typed search parameters | B306 Goose native/Wasm codec, explicit missing/invalid/duplicate outcomes | B017 URL-bound signals/history integration |
| Leave guards and route-match queries | No public guard/match-hook API | B017; define cancellation and lifetime behavior |
| Preload on hover/focus | Documentation host warms allowlisted Wasm after 75ms | B017 application navigation and data preloading |
| Route loader before component creation | Async functions/components have early dispatch; no general route-loader contract | B017/B004; route/input/context boundaries |
| Shared query cache and deduplication | No public router-integrated query cache | B034/B017; identity, scope, eviction and invalidation |
| Typed data and errors | Supported server calls and bounded boundary profiles have native/Wasm examples | B016/B005/B052 broader codecs and recovery |
| Forms, submissions and optimistic results | B014 has bounded server-action/forms slices | B014/B017 progressive forms, navigation/submission integration |
| Revalidation, redirect and response-driven actions | No general router cache invalidation/redirect contract | B014/B017/B034; avoid a duplicate data layer |
| Static generation | Selected URL prerendering, all-supported-route export, mixed hosting manifests | B100 broader dynamic paths and deployment adapters |
| Native/server configuration | Actual selection keys, dev port and custom host entry documented | B027 generic bind/TLS/proxy/request policy |

## Documentation structure

The Learn router overview now leads to setup, filesystem route definitions,
nested layouts, navigation, typed query values and data loading. Existing layout
and URL-query article URLs remain stable and are grouped under Router in the
sidebar. Application configuration has its own standalone Markdown guide.

Keep these articles about implemented behavior. Record future APIs and the
remaining gates here and in the canonical backlog, rather than presenting
hypothetical code-defined router calls as usable code.

## Type safety direction

Ordinary literal anchors should receive build-time destination validation.
Generate helpers/types for parameterized or computed routes from the same route
registry rather than maintaining another constants file. TanStack's typed Link
and navigation APIs are useful references, but do not imply TypeScript checks
arbitrary raw anchor strings. B348 owns the explicit Gandr acceptance gate;
B349 repeats the broader string-contract audit after implementation matures.

## December22 requested documentation follow-up

Rechecked the linked current Solid2 setup, route definitions, layouts,
navigation, data and server-rendering guides, including the Router 2 migration
boundary. Learn now separates executable code configuration from filesystem
route discovery and the unimplemented B351 manual route tree. Navigation adds
location/relative/hash/history, active/pending links, blockers and typed-path
status. Query guidance walks through input, validation, mutation, serialization
and the remaining URL/history reconciliation adapter. It records the actual
empty-value behavior instead of copying Solid's deletion convention. Data
coverage distinguishes caches, forms, revalidation, protected requests and
server resumption from currently qualified async component behavior.

Reuse recommendation remains the adopted goose-url/goose-text codec and shared
route discovery. No runtime API, JavaScript application router, dependency or
new syntax is introduced by this documentation update. Existing topic URLs and
source-backed query/build examples are retained.

## January 1 teaching pass

The [navigation guide](../learn/routing/navigation.md) opens with the checked
anchor source from the filesystem-site sample. It explains pathname, query,
fragment and browser history before describing the documentation site's
optional code warm-up. [Data loading and mutations](../learn/routing/data.md)
starts from two existing examples. Readers can change an input to repeat a
server read and submit a form to publish a confirmed write. The guide links
explicit refresh, readiness boundaries and request context, and puts route
preloading, shared query caching and mutation revalidation under their pending
contracts. The [setup guide](../learn/routing/setup.md) now ends the first-page
exercise with a direct navigation and watch check.

The first lesson for a topic should be a small working task. Keep profile
details in Reference and collected limitations near the example. Future
router behavior remains under B017, B348, B014 and B034.

The follow-up adds exact, source-backed code for a component declaring an
async result, its server read, and an explicit server action. The full
examples are linked for their shared declarations and native adapters.
Gandr starts reads from reactive component inputs. Solid Router can also
start reads at route match, share queries by key, and revalidate those reads
after a mutation. Those router-level contracts remain planned for Gandr.
