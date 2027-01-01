# Documentation coverage and missing-feature review

## Goose foundations

The [Goose learning track](../learn/goose.md) starts with a runnable program,
then moves through values and types, array storage and slices, control flow
and errors, and generic functions and interop. The
[feature overview](../learn/goose/features.md) and each lesson point to the
upstream sections for deeper language rules.

## January 1 comparison with current Solid 2 documentation

The B104 review compared the current Solid Learn and Reference topic groups
with published Gandr guides, then examined the routing, reactivity, data and
mutation teaching paths in more detail. The useful pattern is a short working
task first, an actual example, and a link to the precise Reference contract.
Keep capability status near the example and collect longer limits in Reference.
[Solid Learn](https://docs.solidjs.com/) and [Solid Reference](https://docs.solidjs.com/reference/)
are the comparison sources. The [routing audit](router-coverage.md) covers the
Solid Router chapters and their known gaps separately.

| Area | Current Gandr material | Coverage and editorial follow-up |
| --- | --- | --- |
| Setup, project structure, and testing | [Quick start](../learn/quick-start.md), [Project structure](../learn/project-structure.md), [Testing](../learn/building/testing.md) | The route setup now shows an edit/watch/browser check. Add a complete automated app-test walkthrough using a supported starter. |
| Signals, effects, and structured state | [Reactivity](../learn/concepts/reactivity.md), [Stores](../learn/concepts/stores.md), [Signals](../reference/signal.md) | The signal decision table now points to the right first tool. Lead the stores guide with one change to a record and put profile comparisons after it. General nested per-property stores remain implementation work. |
| Components, children, control flow, and styling | [Components](../learn/concepts/components.md), [Control flow](../learn/concepts/control-flow.md), [Styling](../learn/building/styling.md) | Existing examples cover these in supported profiles. A short props → event → children sequence and a component paired with its real CSS would improve the first read. Broad dynamic composition remains open. |
| Async reads, boundaries, and ownership | [Async dependencies](../learn/concepts/async.md), [Boundaries](../learn/concepts/boundaries.md), [Ownership](../learn/concepts/ownership.md) | The async opening now points to dispatch, boundaries, and server reads. Separate the main teaching path from advanced loop and payload profiles in a later edit. |
| Server functions, forms, and actions | [Server functions](../learn/building/server-functions.md), [Forms](../learn/building/forms.md), [Server actions](../learn/building/server-actions.md) | The action lesson now follows local edit, dispatch, pending state, and confirmed result. Put one argument-validation and authorization checklist near the first server-call example. Shared query caching, automatic revalidation, and general optimistic routing remain pending. |
| SSR, resumption, streaming, and static delivery | [Rendering](../learn/building/rendering.md), [Streaming](../learn/building/streaming.md), [Compiler output](../learn/building/compiler-output.md) | The rendering guide now starts with the request-to-browser timeline. Keep the deployment, host, and streaming profile boundaries explicit. |
| Editor and agent workflow | [Learning path](../learn/learning-path.md), [Editor](../reference/editor.md), [Compiler](../reference/compiler.md) | The learning path now explains how to hand an agent a working example, project profile and diagnostic. Broader editor and observability capabilities continue under B084 and B312. |

The follow-up put exact component, server read, and server action source in
the [routing data guide](../learn/routing/data.md), with the full fixtures
linked beside each sample. The async chapter now opens on a working signal
before saved loops and specialized inputs. The stores chapter starts with a
profile update, and the server functions chapter explains what to validate
and authorize at the boundary. These continue the supported teaching paths
without expanding the public API.

Review the remaining rows before adding navigation entries. Format and naming
comparisons with Solid guide how Gandr teaches its own contracts.

## December 10 baseline

December 10, 2026. Toby requests a Solid-inspired Learn/Reference outline, but
missing features go onto the discussion backlog together with their eventual
documentation. Do not publish speculative API instructions or create a navigation
entry that suggests the capability works. Partial implementations can have real
docs with their supported scope and limits stated prominently.

The organizational references are [Solid Learn](https://docs.solidjs.com/) and
[Solid Reference](https://docs.solidjs.com/reference/). They guide coverage, not
language syntax or an obligation to expose every JavaScript API. No Solid
scroll-tracking source is reused.

| Topic not yet ready for a full guide | Feature work to discuss | Documentation and evidence when implemented |
| --- | --- | --- |
| Project templates, installation and project shapes | B082 distribution/CLI, B093 integrated defaults | Getting Started: install, create, dev/build/check and supported starter shapes; clean-machine exercise |
| General stores and field tracking | B013 broader stores, B009/B010 richer values, B006 dependencies | The bounded flat-record slice now has Concepts: draft updates and Reference: update, using the actual compile-checked StoreUpdate source. General stores and field tracking still need their own implementation and identity examples. |
| Loading, Errored, Reveal and coherent nested boundaries | B005 with B004/B007/B052 | Concepts: boundaries; Reference: accepted primitives, retry and failure/cancellation rules; live nested examples |
| Mutations, actions and optimistic writes | B105 proposal, B016/B002/B052 | Concepts: mutations; Building Apps: writes/forms; Reference: selected canonical mutation API; duplicate/retry/rollback tests |
| General cleanup, context and inherited inputs | B007/B008/B011 | Concepts: ownership/context; Reference: accepted cleanup/provider syntax; disposal and missing-provider diagnostics |
| Forms and broader DOM events | B012/B021/B086 | Building Apps: forms and progressive enhancement; Reference: typed events/bindings; keyboard, validation and replay tests |
| Database reads and reusable shared retrieval | B025, deferred B034 | Building Apps: persistence/data loading; Reference: adapter and cache ownership/invalidation; real application evidence |
| Sessions, authentication and authorization | B083 | Building Apps: sessions/auth and protected routes; Reference: chosen context/security APIs; tested reference integration |
| Rich request/response, middleware and external API routes | B017/B023/B027/B083 | Building Apps: middleware/API routes; Reference: request/response/route contracts; malformed-input and integration tests |
| Dynamic routes, nested GSX layouts, search and typed navigation | B017/B011 | Routing guides and Reference: route parameters, paths/search, history/layout lifetime; native/browser navigation tests |
| Incremental streaming SSR and general handoff | B020/B019/B005/B026 | Rendering guide: streaming and rendering modes; Reference: selected host/boundary APIs; slow-consumer/disconnect cases |
| SSG and static hosting | B100/B027 | Building Apps: rendering-mode choice/static export; Reference: per-route configuration and deployment manifest; real host bypass |
| Cloudflare/server Wasm/native deployment adapters | B027 | Building Apps: deployment/environment setup; Reference: supported hosts/ABIs/capabilities; host-specific smoke tests |
| CSS colocation/scoping and accessible primitives | B092/B086 | Styling/component guides and Reference: selected scope/token/primitive APIs; accessibility and selector tests |
| General shared application imports and browser/server modules | B099 | App structure and Reference: module visibility/imports/capability boundaries; transitive build/separation tests |
| Async streams, live data and richer browser Promise adapters | B004/B047/B080 | Concepts/Building Apps: stream composition; Reference: supported iteration/cancellation/binding APIs; cross-target examples |
| Runtime observability and actionable agent diagnostics | B084/B027 | Guides: debugging, observability, agent repair; Reference: supported codes/hooks and source maps; generated-error cases |
| Guided editor/playground tutorials | deferred B094/B091 | Interactive tutorial after browser/server compiler feasibility; checked source and isolated execution |

Existing native/Wasm examples and bounded profiles remain the evidence for the
published Learn/Reference pages. A table row is not implementation authorization.
The browser-persistent ToDo app also has a Building Apps guide linked to its
actual project source/configuration and running preview; backend persistence,
general forms and the broader B022 application gate remain pending.
Keep existing stable feature IDs and add documentation acceptance to their work
rather than creating competing feature definitions. Migration/comparison guides
may explain differences without introducing compatibility aliases or removed
Solid 1 APIs.


## December 11 implemented-slice audit

[Recent implementation documentation](recent-implementation-documentation.md)
maps each recent implemented slice to its real explorer source/preview and
Learn/Reference section. Static async composition, explicit same-input refresh,
boolean callbacks, delay, cycle diagnostics and tool/publication updates now have
current coverage. This does not close the broader missing-feature rows above;
stronger publication receipts remain selected B001 work.

## Audit scope

The original table is a topic-level map. B104 now also has a [62-page Learn and 35-lesson tutorial inventory](solid-learn-inventory.md) and a [224-page Reference inventory](solid-reference-inventory.md), checked against the current published navigation. Each maps local support, backlog ownership and article/example/acceptance work. This is complete navigation discovery, not a full body-by-body semantic review or parity certification; those reviews occur in the selected feature packets. Adapt Solid 2 behavior to Goose rather than mechanically clone JavaScript APIs.

## Review and implementation cadence

[Feature/example/article workflow](documentation-review-workflow.md) records Toby's request for reviewable increments and focused checks, with the full suite deferred until agreement. The first documentation increment is a Gandr learning path and glossary; the proposed first missing runtime packet is B007/B004 child ownership. Deferred playground/caching questions remain separately deferred.
