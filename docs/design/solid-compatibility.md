# Design reference: Solid 2.0 behavior, Leptos for Wasm

Confirmed by Toby, December 6, 2026.

## Governing principle

The intended product scope is **the full functionality and general high-level API design of Solid 2.0**, adapted to a signal-native Goose language. This includes more than counters or async request dispatch. Existing prototypes are incremental evidence, not a decision to narrow the final framework to their features.

For decisions specifically involving browser Wasm, consult **Leptos**: browser API integration, memory and callback ownership, native/client rendering, DOM agreement, and delivery size. Leptos is an architectural reference, not a source of Rust syntax for GSX. Its implementation techniques must be reconciled with Goose's compiler and memory model rather than copied as ABI assumptions.

**GSX component functions and JSX-like markup are the initial authoring format.** Svelte-like templating remains a later evaluation. The agreed language adaptations so far are `signal` declarations, bare reactive reads, and compiler-lowered assignment. Other API differences should be documented explicitly.

**Implemented syntax change (B046):** use `signal` for both writable source state and read-only derived values. `signal count = 0` creates source state; `signal doubled = count * 2` infers a memoized derivation; `signal count = untrack(start)` explicitly captures an initial value without following it. Canonical examples now use this syntax; the explicit `createMemo` form remains transitional compatibility. `effect(count) { value => print(value); }` adds a first tracked-compute/untracked-apply slice; general effect calls/cleanup and full 2.0 scheduling remain open. See [language behavior and limits](solid-language-prototype.md).

The [current Solid documentation](https://docs.solidjs.com/) explicitly covers 2.0. Use those pages rather than treating older Solid 1.x examples as the target. Examples adapted here are linked in the [example catalog](../../examples/reactivity/examples/README.md).

## Coverage ledger

### Solid 1.x APIs excluded from the target

Checked against the [Solid 2.0 stable announcement](https://www.solidjs.com/blog/solid-2-0-the-long-hold/) and [official migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md), December 6, 2026. Feature coverage means the current 2.0 capabilities and semantics, not a union of Solid 1.x and 2.0 APIs.

- Do not add `createResource`; async belongs in ordinary reactive computations and loading/error boundaries. Existing Goose paired-resource/graph experiments are internal validation fixtures, not a public resource API to replicate.
- Do not add explicit `batch`, `startTransition` or `useTransition` APIs. Default scheduling/coherent transitions and `flush`, `isPending`, `latest` are the reference.
- Do not add `on` or `createComputed`; use tracked memos or compute/apply effects as appropriate.
- Do not add `produce` or `createMutable`; use draft-first store updates.
- Do not add the removed `createSelector` API when borrowing selection-invalidation techniques from Leptos. Solid 2 uses general projections/stores instead; verified against the official migration/store documentation during the collection performance review. Internal subscriber optimizations do not settle a new public API.
- Do not add the removed native-element `classList` prop or `class:` directive syntax. Toby accepts Solid2 `class` object/array values for conditional classes; use bare GSX signal reads. Verified against the current [class reference](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/) and [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md), December15. B204 is in progress; CSS dependency checking remains separate.
- Use `Loading`, `Errored`, `Reveal` instead of `Suspense`, `ErrorBoundary`, `SuspenseList`; use unified `For` modes/`Repeat` rather than a separate `Index` API. Use `onSettled` rather than `onMount`. Evaluate other DOM/helper changes against the migration guide when implementing those areas.

The current compiler and GSX sources contain none of those removed public APIs. The scalar synchronous-write mismatch is now closed, with remaining scope below; avoiding old API names alone does not establish 2.0 compatibility.

“Partial” means a tested slice exists; it does not mean API compatibility or production readiness.

| Solid-oriented capability | Current GSX status |
|---|---|
| Signals, derived values, equality suppression | Partial: integer/boolean and scalar-record signals/memos, bounded record collections; conditional inline text |
| Run-once component setup, fine-grained view updates | Partial: static instances plus bounded keyed row scopes, generated dependency masks, preserved DOM |
| Props and composition | Partial: live read-only integer/bool/record props across static and keyed component instances |
| Scheduling, batching, `flush`, `latest` | Partial: committed scalar reads, staged writes, automatic microtask commits, explicit flush and event-expression latest projections; bounded whole-owner async held frames in the separate async-view profile; async-view latest and return-valued flush callbacks pending |
| `untrack` | Partial: compiler expression excludes static dependency edges; scalar initial seeds and mixed tracked/untracked formulas tested |
| Dynamic tracking and selective dependencies | Partial: one static conditional async signal tracks its source selector and selected arguments, preserves active pending work across inactive edits and rejects obsolete results. Other expressions retain conservative dependencies; keyed cells publish independently. General branch-sensitive graphs remain pending |
| Effects: separate compute/apply, cleanup and ownership | Partial: scalar/text/flat-record triggers, selected helper calls and multiple explicit scalar-handle cleanups in reverse order after DOM publication; general captures, async effects and dynamic ownership remain pending |
| Stores, draft updates, projections, derived stores | Partial: bounded scalar/nested value records, indexed nested leaf drafts and transactional bounded list push/insert/remove/clear; whole-record/list dependencies remain. General projections, property subscriptions and unrestricted stores remain pending |
| `Show`, `Switch`/`Match`, `For`, `Repeat`, dynamic component lifetimes | Partial: explicit-selector `For` over bounded scalar records, retained row state and generation-checked events; nested lists, other controls and async ownership pending. [Contract](keyed-rendering.md) |
| Children/render props, callback props, context and refs | Partial: one live named child block for `For`; static zero-argument/scalar/text/flat-record/imported-enum owner callbacks and forwarding implemented; named Children props, optional empty defaults and exact-once forwarding preserve lexical bindings. Nearest nominal ancestor values and typed callbacks work in the default synchronous profile. Job-free and private non-streaming async views accept inherited integer and boolean values. Render factories, broader refs, structural interfaces and keyed/async callback generalization remain pending. |
| Forms and broader DOM events | Click actions plus static checkbox checked properties and typed change payloads in the default profile. Bounded owned text/search inputs and textarea now work in the default profile (B137/B138). B151/B152 add static single selects, radios and local submit handlers with native required validation. Broader keyed/async controls, FormData, general domain validation remain pending. A separate static [action profile](server-actions.md) now submits explicit native writes. [Contract](dom-forms.md) |
| Async computations and async iterators in the reactive graph | General typed task runtime plus a separate scalar async-function compiler profile; generated function frames pass native/Wasm/HTTP checks. Zero-to-four scalar arguments and bounded string/flat-record results are supported. A separate async signal/component profile supports static child lifetimes, independent publication for disjoint changes and coherent shared refreshes and resumes completed SSR; zero-argument initializers run once per owner. Dynamic mounting/output removal, nested values/collections and general iterators remain pending; bounded saved count/range loops and nesting have native/Wasm continuation evidence. [Functions](async-compiler.md), [signals](async-signals.md) |
| Explicit refresh/retry | Partial: staged fire-and-forget `refresh(asyncSignal)` retries unchanged and zero-argument inputs, invalidates transitive dependent work and retains unrelated jobs/coherent views. Returned settled promises, `await refresh(...)` and `affects(...)` are not implemented. [Contract](async-signals.md#same-input-refresh-and-retry--december-11) |
| `Loading`, `Errored`, `Reveal`, nested boundaries and recovery | Partial: nested nearest-boundary Loading with one async-owning child, static fallback, retained refresh and conditional remount reset. Bounded Errored adds a named typed fallback, scoped retry, retained local state and completed-error resumption. External async props, richer Loading fallback/on/reset, bounded Reveal supports direct Loading groups with eager work, sequential/together/natural release and collapsed sequential tails. Direct nested Reveal adds composite slots, minimal readiness and local order. Direct built-in nesting and Loading/Errored/Reveal composition now work with one error scope and visibility-checked retry, including native server calls and generated browser RPC. Up to eight static nested error scopes add nearest handling, independent failure records and ancestor retry/visibility guards. Fallback-thrown escalation, pending indicators, combined multi-error RPC validation and streaming remain pending. [Nested errors](nested-errored.md). [Contract](loading-boundaries.md) |
| Actions and optimistic state | Partial: explicit event-triggered server action, queued scalar preparation, app-owned pending proposals and confirmed-result retention in a separate static profile. General concurrent optimistic transactions/revalidation/typed error UI remain pending. [Contract](server-actions.md) |
| Server functions and typed transport | Partial: separate server input, native direct calls and generated typed browser POST references/registry with bounded string/flat-record results. The action profile additionally supplies a native-only RequestContext with trusted user_id/authenticated projections (B177); ordinary async reads/SSR context, rich parameters/errors and general mutation contracts remain pending. The separate [action profile](server-actions.md) supplies an explicit bounded form-write slice. [Contract](server-functions.md) |
| Routing, navigation, metadata and app tooling | Partial: Goose-written filesystem discovery for static nested/group/index GSX pages, titles, generated native dispatch and verified page-build reuse; document navigation only; dynamic params/layouts, client navigation and watch/HMR pending. [Contract](routing.md) |
| Document head and SEO metadata | Partial: static component-authored `Title`/`Meta`, collection across static components, title/identity overrides and escaped native head output; reactive updates, cleanup/restoration and richer head APIs pending. [Contract](document-head.md) |
| Native SSR and browser activation | Partial: generated HTML and validated bounded binary state; opt-in static scalar output now streams native shell/slots/patches and activates only the completed image. Streaming UI boundaries, dynamic output and partial activation remain pending. [Contract](compiler-output-streams.md) |
| Lazy page modules and islands | Partial: discovered interactive pages receive separate Wasm modules and native state; static docs need no Wasm. Client-router lazy navigation and deploy packaging pending; island partitioning deferred |

This is a scope ledger, not a claim that Solid's APIs can all be mapped mechanically onto the current compiler.

## Scheduling contract and remaining gaps

Solid 2.0 stages writes and commits them on a microtask; immediate reads see committed values unless explicitly projected/flushed. The compiler now implements that scalar contract: bare reads remain committed, compound/updater targets use queued values, all sources commit before memos and DOM/effects publish, and same-turn dispatches share one browser microtask. `flush()` supplies an explicit event/host boundary; `latest(expression)` currently supports event expressions. [Local contract and tests](reactive-scheduling.md), [Solid scheduling](https://docs.solidjs.com/concepts/reactivity/#when-updates-land).

Tests establish the specified scalar slice across native and Wasm, including real Chromium/Firefox microtasks. They do not establish full 2.0 conformance: return-valued flush callbacks, native loop wakeups, general async boundaries/ownership, concurrent optimistic lanes and async-view `latest` remain pending. The separate [async-view profile](async-signals.md) implements held whole-owner scalar frames only. Async lowering must extend this contract rather than reverting to synchronous signal reads or bypassing coherent commits.

### Async comparison boundary — December 15

Solid2 does not inherently serialize sibling requests or require rendering to
start them. Eager memos, upfront requests and `Promise.all` can overlap
independent work; the router can also start matched lazy/preload levels
together. Solid's documented waterfall cases are more specific: consuming a
pending value can stop a function body before later source-order work is
reached, so the independent work must be made explicit. See Solid's
[createMemo reference](https://docs.solidjs.com/reference/solid-js/reactivity/create-memo/),
[async-waterfall diagnostics](https://docs.solidjs.com/reference/solid-js/diagnostics/async-waterfall/)
and [SSR/router waterfall diagnostics](https://docs.solidjs.com/reference/solid-js/diagnostics/ssr-boundary-waterfall/).

Gandr's authoring distinction is narrower: in the bounded async profile,
statically eligible independent `let` bindings are lowered to concurrent
starts automatically. This does not remove genuine data, branch, side-effect
or explicit-`await` barriers, and it is not a universal runtime or performance
claim. Rendering and request dispatch remain separate concerns in both the
comparison examples and the current Gandr contract.

## Leptos reference checklist

For a Wasm-specific change, consult the relevant implementation/documentation and record the applicable lesson, Goose-specific constraints, and local verification:

- [JavaScript and browser API integration](https://book.leptos.dev/web_sys.html): host capability and callback boundaries. Our existing bridge remains Goose-specific; wasm-bindgen is not being adopted implicitly.
- [Hydration pitfalls](https://book.leptos.dev/ssr/24_hydration_bugs.html): verify matching server/client structure and browser parsing. Our binary resumption is a separately tested design, not something established by Leptos's hydration model.
- [Wasm binary size](https://book.leptos.dev/deployment/binary_size.html): measure complete delivery and optimization tradeoffs. Goose compiler flags and libraries require their own measurements.
- [Leptos ownership/lifecycle](https://book.leptos.dev/appendix_life_cycle.html): investigate cleanup and disposal when adding dynamic scopes; do not infer native/Wasm byte compatibility from another language's implementation.

These references were reviewed for this update. The lifecycle chapter's distinction between component structure and reactive ownership, and its arena-backed signal handles, are particularly relevant to later Goose scope design. No new dynamic ownership feature is claimed here.

## Next implementation focus

**Graph compilation clarification, December 7:** compile types, lexical bindings, graph templates, statically provable dependencies and continuation sites; retain scope-owned runtime state for scheduling and dynamic node/edge activation. Dynamic components, conditional reads and value-dependent async work require runtime support. Prefer specialized generated paths over a generic graph interpreter where possible, but do not assume all topology is permanently fixed. Compiler-generated instrumentation remains responsible for supported dynamic tracking, including correct context ownership across suspension; do not keep one ambient tracking context open across await. This is the intended B004/B006 direction, not an implemented dynamic graph claim.

**Async authoring clarification, December 7:** async producers such as `fetchUsers` are ordinary user-defined async functions. A signal consuming their eventual typed result receives compiler-generated task/continuation/dependency wiring; accepted completions commit and invalidate synchronous or asynchronous dependents as appropriate. Do not special-case fetch-like names or require authors to subscribe and assign resolved results manually. Supported function/await boundaries must preserve reactive dependency semantics. Exact function syntax and lowering remain B004 work.

**Declaration decision, December 8:** functions that may suspend explicitly use `async fn`; automatic dependency waiting remains available inside them, with `await` for explicit sequencing. An async declaration's `-> T` names its eventual successful value; generated task handles stay internal for ordinary dependency-based authoring. Ordinary synchronous helpers receive resolved arguments, with dependency waiting at their invocation site in the async caller; they do not need async marking solely because an argument arrives later. This does not establish helper purity or permission to reorder effects. Component invocation exposes its output handle immediately while an owned producer can suspend. Detailed function/call types and component producer marking remain open; this is an accepted design direction, not implemented compiler support.

Use translated examples and the scalar scheduling fixture as conformance targets. Define typed tasks and extend owned scheduling to async memos/loading/error/reveal boundaries. Broader typed values, lifecycle scopes and dynamic composition must remain general language/runtime features rather than demo-specific cases.

**Server-function direction, December 9:** follow current Solid 2 [server functions](https://docs.solidjs.com/building-apps/server-functions/): explicit server body, native in-process calls, generated typed browser RPC reference, no server-only imports in the client and ordinary async reactive consumption. Toby accepted this direction; [B016 contract and bounded first slice](server-functions.md) distinguish implementation from richer types/auth/mutation work.

**Typed scalar async extension, December 10:** defined functions/helpers and generated server references now support mixed integer/boolean parameters and results, with boolean signal inference, canonical wire validation, false-result readiness and native/Wasm conformance. This is a bounded scalar type extension, not records/strings, dynamic async ownership or new Solid API compatibility. [Contracts](server-functions.md).

**Owned result extension, December 10:** shared flat records and bounded UTF-8 string results now traverse ordinary async wrappers, signals, native SSR and generated browser RPC with coherent publication. This adds base types; it does not introduce a legacy resource API, complete general string/store support or prove new Solid UI compatibility. [Contract](async-values.md).

**Application-state clarification, December 10:** keep ordinary async graph readiness and Solid 2.0 boundary/action semantics; evaluate TanStack for typed URL state, shared query/cache identity, preloading, invalidation and mutation reconciliation rather than copy removed resource APIs. These complementary app-wide contracts remain incomplete. See [requirements and references](application-state.md).

## Expanded async component requirements — December 11

[Async component roadmap](async-component-roadmap.md) details B004/B005/B007/B010/B011/B020/B026/B052: independent owners, runtime children, Loading/Errored/Reveal, generated output, transport backpressure and activation. It separates existing evidence, accepted behavior and open API/ABI choices. Current Solid component references and the migration guide were reviewed for the expansion; no new boundary implementation or legacy API was added.
