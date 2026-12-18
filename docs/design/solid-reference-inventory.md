# Solid 2 reference inventory

Reviewed December 11, 2026 against the current official [Solid reference](https://docs.solidjs.com/reference/). The machine-readable inventory is [solid-reference-inventory.json](solid-reference-inventory.json).

This is the detailed companion to [documentation coverage](documentation-coverage.md). It answers “what does the current reference expose, what does Gandr actually have, and what would a reviewable next packet require?” It is not a parity claim and it does not authorize implementing every JavaScript export. The JSON contains 74 curated topic rollups plus an exact 224-link `navigationPages` snapshot, including overview/package pages and each diagnostic link exposed by the current navigation.

## Reading the inventory

Every rollup records the canonical Solid page, category, status, existing backlog IDs, a real Gandr documentation route/example when one exists, and the concrete feature/documentation/evidence work still needed. Every navigation row additionally records the exact extracted href/title, an explicit review depth (`navigation-only` or `navigation+local-contract`), evidence sources, and feature/documentation/acceptance work. `partial` means a tested bounded slice, not compatibility. `adapted` means Gandr deliberately uses Goose-native syntax or compiler lowering. `deferred` and `not-applicable` preserve explicit design exclusions. `needs-decision` is reserved for a product choice whose contract is not selected yet.

The reference navigation currently groups `solid-js` into reactivity, stores, lifecycle/actions, context, JSX components, advanced helpers, types and diagnostics; `@solidjs/web` into rendering, head, components, JSX properties, server functions, request/response and performance; and separate router, meta, Vite-plugin and filesystem-routing packages. Those groups and their API/page entries are represented in the JSON file. Grouped diagnostics and type pages remain grouped where the upstream reference presents them as one generated page.

## Important adaptations

Gandr’s canonical forms are `signal count = 0`, derived `signal` declarations, bare reads, GSX and compiler-generated async/task wiring. The inventory therefore maps `createSignal`, `createMemo`, `createEffect` and related accessor types to Gandr forms rather than proposing getter/setter aliases. Likewise, current B003/B004/B016 task and server-function contracts are mapped to Solid’s async/action surface without restoring removed `createResource`, `batch`, `startTransition`, `useTransition`, `on`, `createComputed`, `Suspense`, `ErrorBoundary`, `SuspenseList`, `Index`, `createMutable`, `produce` or `createSelector` APIs.

The strongest current implementation clusters are scalar scheduling/signals, bounded keyed collections, typed async functions and server functions, static filesystem routing/Markdown layouts, static head extraction, browser bindings, output regions and source-backed documentation. The major review packets are general stores/field tracking, owned async UI boundaries, dynamic children/owners, actions and optimistic writes, typed navigation, request/response/deployment contracts, streaming SSR and broader diagnostics.

## Coverage limitations

The official reference is generated and can change. This snapshot is dated and uses the public navigation and canonical page URLs, not a scraped copy of upstream source. The exact URL set was extracted to `build/b104/solid-reference-links.json`; the inventory compares equal to that 224-link set. 35 rows are navigation-only and 189 additionally map local contracts; none certifies upstream article semantics. a status is based on the local design contracts only for the curated rollups, never on matching names. Existing docs routes are listed only when they describe an implemented or explicitly bounded slice; a `null` route is intentional. Before implementing a packet, re-check the upstream page and the linked compatibility/migration ledger, then add a real source example and focused acceptance evidence.

The next useful increments should be selected by topic (for example, one Loading/Errored/Reveal slice plus its guide/example/tests), so the user can review language shape, semantics and article wording together. Do not turn this inventory into a bulk API implementation.

## Sources

- [Solid Reference index](https://docs.solidjs.com/reference/) — package and API navigation reviewed December 11, 2026.
- [Solid 2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md) — exclusions and migration direction.
- [Gandr compatibility ledger](solid-compatibility.md) — local status and Goose-native design decisions.
- [Documentation coverage](documentation-coverage.md) — topic-level Learn/Reference gaps and feature owners.
- [Backlog](burndown.md) — B-ID ownership and implementation evidence.

## First implementation packet from this inventory

[Independent static async children](independent-async-children.md) now supplies
static lifetimes, explicit renderer handles and coherent/disjoint publication,
with source-backed Learn/Reference pages. This updates the related ownership
foundation; arbitrary root/observer construction, ambient owner rebinding,
cleanup, dynamic mounting and boundary APIs remain missing.

December 11 Loading increment: the Loading rollup/navigation entry is now partial
with `/docs/reference/loading`, `/docs/concepts/loading` and the real
Loading.gsx example. Nested nearest-boundary first readiness and retained refresh
are implemented; nested readiness, external async props, richer fallbacks and
on/reset remain. The overall B005 target stays open.

Nested readiness follow-up: `/examples/nested-loading` and the same Learn/Reference guides now cover nearest-scope fields, both completion orders, hidden settlement and coherent refresh. Richer fallback/reset APIs, external async props and Errored/Reveal remain partial requirements.
