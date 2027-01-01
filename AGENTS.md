# Project workflow

Active toolchain pins (December18): native Goose v2026.6 and Goose-to-Wasm
v2026.6-10, installed alongside the previous releases. Use the root launchers
and scripts/install-toolchain.sh rather than historical versioned paths in
evidence notes. Matching browser host sources are pinned in
third_party/dependencies.json. U001 still reproduces on the newer direct-Wasm
backend; see docs/design/upstream-followups.md and the versioned baseline.

## Keep work and verification proportionate

For Goose/Gandr implementation or resource-sensitive review, use the repository
skill [goose-gandr-authoring](docs/guide/goose-gandr-authoring/SKILL.md), also
available offline as `gandr guide goose-authoring`. It derives ownership,
buffer/layout and feedback practices from the pinned SDK; apply it to the
changed code rather than starting an unrelated optimization pass.

Toby's December26 direction: deliver the requested change without getting caught
in the weeds. Prefer the simplest implementation that meets the request. Do not
turn small documentation, CLI or template changes into broad release work,
additional infrastructure, or repeated packaging and publication cycles.

Choose the smallest meaningful checks for the changed behavior. Reuse existing
coverage; remove redundant tests and repeated builds instead of treating an
ever-growing checklist as the workflow. Recheck after a relevant change, failure
or concrete unresolved concern, then stop when those checks pass. Run browser,
sanitizer, full-suite, SDK installation or website publication checks only when
the affected behavior or requested release checkpoint warrants them. Keep
distinct correctness and safety coverage; do not delete useful checks merely
to reduce a count. This direction governs how to apply older validation lists
below: they are not mandatory sequences for every small change.

Toby's December28 publication direction: when asked to commit, push and upload
an already validated website, reuse the matching build and verification results.
Do only the remaining deployment packaging, commit/push/upload and one quick
live smoke check. Do not automatically create another clean source archive,
reinstall dependencies, rebuild the site, repeat Worker/browser suites or prepare
an alternate watch-mode build as part of that request.

Expand verification only for a relevant source change, stale or inconsistent
artifacts, a failed check, a concrete unresolved concern, or an explicit request
for fresh qualification. State the specific reason before adding that work.
Apply generic deployment checklists to outstanding work rather than restarting
completed validation; finish the requested publication and stop.

Before adding a new test file, check the existing feature's fixture/table for
an appropriate place. For compiler rejection tables, prepare the unchanged
compiler once and reuse it unless launcher/preparation behavior is the subject
of the test. Do not build an artifact that is overwritten before its first
consumer. Review distinct coverage and execution cost rather than line count.

Use `set -e` for dependent check batches, or inspect every exit status; a passing
formatter does not establish a passing typecheck. For compiler edits, use
`scripts/goose check --debug packages/compiler/gsxc.goose` for fast parse/type
feedback without building a native executable. Check the entry file so shared
module imports are present. If guide data is missing in a new worktree, prepare
it with `scripts/gsguide "$PWD" "$PWD/build/compiler-guides"`. Rebuild `gsxc`
when ready to exercise generated artifacts; this fast check does not replace
the focused runtime check for changed code generation.

When shell commands include verification, stop on a failing check; a later
format/diff check must not mask its exit status.

Use one focused test selector per invocation. Invalid or ambiguous selectors
must fail before execution, rather than silently ignoring requested work.

## Dogfood Goose and Gandr without replacing useful infrastructure

Toby's December30 direction: remove unused/superseded code and prefer Goose/Gandr
for new first-party behavior, generators and small utilities where they fit.
Consult existing Goose libraries first. When touching a small Python script,
consider whether a simple Goose implementation would improve dogfooding and
maintenance; migrate incrementally when justified. Do not create extra code or
reimplement established libraries merely to improve language-percentage reports.
Keep the Python/doit website generator and useful packaging/process tooling;
rewriting that system or its dependencies is not the goal. Preserve existing
consumer/runtime boundaries and use proportionate checks for each actual change.

## Package installation must not execute package code

Toby's December26 requirement: dependency/tool installation is data-only fetch,
verification and unpacking. Do not introduce package-provided install/lifecycle
hooks, automatic compilation/generation, or executable probes (including version
queries) during install. Building a tool and running it are separate explicit
operations. Reuse Goose fetching where appropriate, but do not treat a pin/hash
as authorization to execute package CMake/build logic. Root-owned build.goose
and authorized direnv files are explicit code-execution boundaries, not metadata
to evaluate while installing or inspecting an untrusted package. Keep the SDK
bootstrap installer's own trust boundary documented separately from dependency
hooks; do not claim downloading/verification alone makes executable code safe.

## Parallel release execution

Toby approved this workflow December22: for ongoing release work, use up to
three parallel implementation agents on substantial, implementation-ready
slices, with one integration owner. Keep validation running independently when
its source snapshot, outputs and reserved ports do not collide. A status
question normally steers the active work rather than cancelling it.

Give each lane explicit backlog IDs, source ownership, acceptance checks and an
isolated first-party source/build workspace. Reuse pinned toolchains read-only;
keep temporary homes and generated outputs local to that workspace. Do not
modify `.git` merely to create isolation. The integration owner brokers shared
compiler interfaces and merges reviewed hunks; agents must not concurrently
rewrite shared `common`, parser, lowerer or LSP files in the main workspace.

Toby's December26 direction: use separate Git worktrees for parallel lanes.
When committing a checkpoint is authorized, base those worktrees on that reviewed
commit rather than stale HEAD or a stash of the main tree. Each lane keeps its
own build/cache output. The bootstrap verifier rejects symlink tool paths;
where supported, hard-link pinned toolchain files into ignored `.tools/`
directories to reuse their bytes, and treat every linked file strictly read-only.
Do not weaken validation or share mutable build/cache directories to bypass this.

Integrate coherent batches, freeze their source for combined checks, and let
other lanes continue in isolation during validation. Batch website/SDK
preparation after several completed slices or a requested checkpoint instead
of repeating full publication between small repairs. One owner controls
compiler bootstraps, live listeners, SDK selection and publication artifacts.
Retain the last qualified website/build for rollback throughout.

Create isolated workspaces from an explicit source allowlist. Never recursively
copy the repository: exclude `build/`, `results/`, `.git/`, `node_modules/`,
`.tools/`, `.goose-home/`, and dependency environments such as `.pixi/`. Point
tools at the canonical pinned installations read-only instead of copying them.
Check free disk space before large builds and declare the lane's expected
footprint. Preserve source patches, failure logs and compact qualification
reports before removing regenerable intermediates. Do not retain every stale
native library generation; protect current snapshots and the retained rollback.

Prioritize measured bottlenecks and useful core-language/tooling increments
over a long sequence of small guide edits. Evaluate bounded compiler/builder
parallelism and unnecessary invalidation when they block progress; preserve
artifact identity, cache correctness, source-generation fences, cancellation,
draining and atomic publication. Parallel functional validation does not
authorize benchmark runs, unmeasured speed claims, broader APIs, remote
deployment or an installed-SDK replacement.

## Check existing Goose libraries first

Toby's standing direction (December 16): whenever discussing, planning or
implementing a new capability, or revisiting an equivalent first-party
implementation, consult both [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
([searchable directory](https://carabistouflette.github.io/awesome-goose/)) and
[Goose Index](https://github.com/safdafang/goose-index)
([searchable directory](https://safdafang.github.io/goose-index/)). Look for
existing libraries before designing another implementation. Assess existing
Gandr code for replacement or simplification when relevant work is picked up.

Inspect promising projects' actual APIs/source, compiler compatibility, licenses,
platform/native dependencies and evidence. A directory listing or star count
alone does not establish fit. Give a brief reuse/adapt/build recommendation;
record useful findings in the existing feature's design/backlog notes. Preserve
Gandr's supported semantics and consumer-tooling constraints. Research alone
does not authorize a broad migration. Reference inventory:
[ecosystem-integration-review.md](docs/design/ecosystem-integration-review.md).

## Repository layout

Standalone research projects, exploratory compiler checkouts, comparison tools
and their downloaded toolchains/artifacts belong in a sibling workspace such as
`/home/toby/dev/gandr-research`, not in this repository (including `build/`).
Keep concise findings and backlog/design references here; production framework
code and its normal build/test outputs retain the documented layout below.

The canonical source layout is documented in [docs/design/repository-layout.md](docs/design/repository-layout.md).
Compiler sources are under `packages/compiler`; reusable highlighting, formatting
and routing have named packages under `packages/`. The native CLI is in
`packages/cli`; optional batteries are in `extensions/`. Runtime
packages are under `packages/runtime`; the native server is `packages/server`; browser
bridges are `packages/browser`; runnable source examples are under `examples`; and
tests are under `tests`. Website authoring is under `website`, while generated
outputs belong under `build`; any pre-migration generated backup outside the
repository is temporary and must not be treated as a source directory. Keep `results/` immutable for evidence and
historical provenance. Use the root commands `make build`, `make run`,
and `npm test`; do not initialize or modify `.git` as part of layout work.

## Local ports

Standing authorization (December 17): after a successful website build and
appropriate checks, refresh the local development website on port 5575 without
requesting permission again. Verify the existing project-owned listener before
replacing it, retain failure logs and a recoverable prior build, and stop owned
staging listeners afterward. Earlier task checkpoints saying to leave main5575
unchanged were scoped to those experiments; this later user instruction governs
normal dev-site updates. It does not authorize remote deployment or Git publication.

Use the Gandr block **5575–5599**, configured in [config/ports.json](config/ports.json): reactor/landing/docs on **5575**, original prototype on **5576**, fixed test ports **5577–5589**, alternate preview **5590**. Keep all project listeners inside this block; do not pick arbitrary ephemeral test listener ports. `scripts/sync-ports.py` generates `build/config/ports.goose`; builds run it automatically. JS/Python tests read the same JSON. Existing historical listeners are not automatically stopped.

The shared registry is `/home/toby/dev/toby/data/local-port-inventory.json`. Gandr's 5575–5599 reservation was applied and verified December 7, 2026. Maintain it using the collision-checked additive updater `scripts/register-local-ports.py` (dry-run by default; `--apply` requires authorized filesystem access). Verify the registry after any update; the original registration diff is retained in `scripts/goose-port-registration.patch`.

## Overview

The shared registry was verified December 8 with benchmark port purposes included. The benchmark server uses **5591**; reserved Chrome/driver settings are **5592/5593**. The supported Puppeteer runner uses CDP over pipes instead of opening a debugging listener. Read [framework-benchmark.md](docs/design/framework-benchmark.md) before changing driver configuration or publishing scores. Keep failed attempts and immutable run metadata; never infer success from an upstream exit code alone. Primary comparison targets are Leptos, Solid, React, Vue and Svelte (Toby expanded the performance-page comparison group); website policy pins are in website/benchmarks/comparison-policy.json; execution pins are in the separate local fork’s gandr/upstream.json; archive older vanilla harness runs instead of showing them as primary comparison tables. Reference sources/build instructions now live in /home/toby/dev/gandr-benchmarks/js-framework-benchmark/gandr/. Normal Gandr builds must not require that checkout; website result validation is website/buildtools/benchmark_results.py. `--quiet-machine` records user-confirmed quiet without claiming CPU isolation; `--compare-runs BEFORE AFTER` measures checksum-verified archived renderers under separate discovery labels. Preserve per-role renderer provenance; do not merge archived-build experiments into the primary six-framework matrix.

The experimental `gsxc --collections --support HELPERS.goose` profile is documented in [client-collections.md](docs/design/client-collections.md). It emits runtime-sized client rows from the shared AST and general collection runtime. The cached-template backend uses compiler-generated binding locations and bounded 128-row dynamic-value packets (manifest format 4 / cached-template-v3); ordering and identities remain compiler/runtime controlled. Preserve matching Wasm/bridge versions; B068 evidence and tradeoffs are in collection-templates.md, with B067 retained as the measured baseline. B070 implements scoped whole-list clears and generation-checked partial removal batches; see collection-removal.md before changing those guards. B072–B074 add conservative binding dependencies, narrow scalar/key-equality routing, cached root/row binding metadata, three owned draft buffers, borrowed record reads and an unchanged-key reconciliation bypass; consult collection-refresh.md. Opaque/general expressions retain scans; this is not general field tracking or a dynamic reactive graph. Preserve separate validation scratch and the committed key index, transactional rejection and committed reads while rotating buffer roles. It is separate from the default bounded resumable backend: row-local i64/bool source signals and readonly memos now retain keyed generations (tests/row_state.py), and named scalar values pass through readonly child props while synchronous local scalar effects run after DOM publication; collection SSR/resumption, root lifecycle, nested lists and general async/draft recovery remain open. The separate `--collections --functions --support` shape owns one private async i64 Program per keyed row with one direct i64 member argument (at most 32); preserve per-Program scope owner, dispatched-token checks, cancellation before reuse and Loading readiness independent of numeric zero. Direct row event handlers may only call `refresh(result)` on their async result: queue invalidation until normal flush, retain ready content, coalesce repeated requests and cancel/drain superseded Program scopes. Reject stale row refresh authority after removal/reinsertion. Argument changes cancel/drain the old Program and publish an owned props/result snapshot; keep root/draft source reads on the original committed buffer while rendering from the visible row vector. Advance cells on async-only publication, preserve equal-result prop updates and clear readiness when a changed argument fails. It does not compose with other row locals/effects/lifecycle or shared mutation transactions. One lexical Errored per async row can wrap its async-declaring intrinsic-root component and project safe FailureInfo; its pure fallback permits direct public member text and reset-only handlers. Retry uses both row generation and failed Program owner; publish a new epoch after refailure, retain fallback during retry, and reject old/plain-event resets. Without Errored, unhandled failure closes the collection owner and reports to the host. See docs/design/async-collection-rows.md and tests/async_collection_rows.py. Component-level synchronous row onSettled setup now runs once per generation after DOM/effects and publishes scalar continuation writes. Direct row event onFlush/onSettled registrations preserve global phase FIFO, separate flush publications and batched settled reads/writes; preflight enforces 16 pending registrations per row generation before event writes. Scalar row effect handles clean up on rerun, removal and disposal with copied scalar arguments. Component row onSettled additionally owns scalar cleanup pairs; release them in reverse order before effect cleanup, and immediately release a handle returned after reentrant disposal. Event lifecycle bodies may assign scalars and register nested one-shot hooks, without cleanup ownership. Reserve direct-child registration capacity before callback writes/helper acquisition; overflow skips that body while preserving sibling drains. Compile nested descendants exactly once and keep all sites within the shared 16-site cap. Named void zero-argument row callbacks expand into event/setup bodies before validation and preflight; preserve source locations, distinct registration callsites and recursion/depth/action guards. Do not describe the benchmark prerequisites as full B009/B010/B013 completion.

The root [README.md](README.md) is the high-level introduction for other projects and agents: motivation, influences, language direction, implemented scope and documentation map. Keep its capability claims consistent with current contracts/evidence when major milestones land.

The landing/docs site uses discovered `website/routes/**/*.gsx` pages (`fn Page()`), shared definitions in `website/components.gsx`, `website/site.css` and the native shell in `website/server.goose`. Website-only assembly lives in `website/host` and `website/buildtools`; reusable native transport/consumer hosts remain in `packages/server`. Build pages via the thin `scripts/build-site.py` wrapper or the complete `website/build.py` (root `make build` / `scripts/build-reactor.py` remain compatible). See [routing.md](docs/design/routing.md) for static index/nested/group conventions, metadata, validated page caches, page-specific Wasm and explicitly unsupported dynamic/layout/client-navigation features. Routing generation and the GSX compiler are Goose; Python only orchestrates builds. Preserve dogfooding: page content and interaction state belong in GSX/Goose, with the generic host bridge supplying browser capabilities. `build/site_routes` and `build/public/pages` are generated outputs, not authoring sources. Keep design-only async examples labeled and avoid implying full framework compatibility.

The public `/learn/examples` teaching area is authored through `website/examples/catalog.goose` and `website/routes/learn/examples/` wrappers (old `/examples` URLs remain compatible aliases); [website/examples/README.md](website/examples/README.md) describes the workflow. When adding a capability, add/update its actual source example, catalog entry, applicable live preview and verification. Keep displayed source generated from the real file and label runtime-only/code-only limits. `tools/examples.goose` generates GSX display components; Python only orchestrates. Run the site's source-fidelity/live-preview checks and the capability's own tests. The explorer does not by itself complete B001/B015. Native button view switching remains GSX/Wasm; do not add a separate JavaScript application model.

The VS Code extension is in `editors/vscode`; package with `python3 scripts/package-vscode.py` and check grammar changes with `npm test --prefix editors/vscode` using real TextMate/Oniguruma. The private extension supplies lexical GSX/Goose/Markdown-fence highlighting, a thin executable GSX formatting adapter and a thin native-LSP client. Analysis stays in the Goose compiler; component queries currently require successfully parsed source. The site's separate Goose HTML highlighter lives in `packages/highlight/syntax.goose`.

Page document metadata is authored with built-in static `Title`/`Meta` GSX components; `.meta.json` route sidecars are rejected. See [document-head.md](docs/design/document-head.md) for collection, escaping and last-declaration rules. The compiler emits a separate native head fragment, without body placeholders. Reactive metadata, disposal restoration and richer head/route configuration APIs remain unimplemented; do not describe static extraction as a complete Solid head registry.

For optimization iterations, run Gandr only (and a prior Gandr build when needed for stability); do not rebuild or rerun other frameworks unless Toby explicitly requests it. The runner defaults to Gandr only; `--compare-runs` measures archived Gandr versions, and `--all-frameworks` is an explicit opt-in. Preserve existing reference results and their provenance. Keep focused timings separate from the complete comparison matrix instead of silently replacing cells from another run. Toby confirmed the machine was unused for the B076 timing pass on December 9.

B076 bookkeeping uses i32 validation/index entries, an adaptive cleared validation prefix and the existing committed index during matching. Preserve the scratch/index separation and resolve matches before slot mutation. Slot snapshots bulk-copy on collection commits: reintroducing a whole-record compare guard needs measurement, since it was slower for these fixed records. See collection-bookkeeping.md and `scripts/check-collection-bookkeeping.py` for collision/capacity/window/lifetime checks in native ASan/UBSan and Wasm. The delivery-size table is explicitly tied to saved build artifacts; do not mix it into timing ranks.

B078 adds schema-generated semantic row comparison and a reusable dirty-position list for unchanged-key commits; see [collection-dirty.md](docs/design/collection-dirty.md). Strings compare live bytes, not fixed-capacity slack. This still scans for changes and does not intercept helper writes. Preserve conservative structural/scalar/opaque paths, skip redundant discovery and retain the dense-list fallback (at least 32 dirty rows and one eighth of the list). All 74 collection checks pass. Toby lifted the earlier pause by confirming the machine idle; quiet Goose-only validation is complete. Final comparison `20261209T214153Z-d5e435a3` measures the current renderer first, baseline second; resolve roles from source IDs. Update script improves 36% with unchanged total; dense no-op-DOM diagnostics remain 4–5% slower. The site shares completed/planned lists and measured evidence between `/performance` and `/optimizations`. Keep the primary six-framework matrix separate; delivery sizes use final Goose smoke `20261209T214100Z-e8e5f2d2` and the saved Leptos artifact.

## Backlog and responses

The first Git publication is an unversioned source-readiness checkpoint, not a release milestone. Current milestones are **0.1 Core Language**, **0.2 Framework and Developer Workflow**, **0.3 Batteries Included / Extensions**, **0.4 Benchmarks and Optimization**, and **1.0 Stabilizing**. This December17/18 decision supersedes older versioned Initial-git notes below. The ToDo sample remains browser-persistent initially; its persistent backend is deferred until1.0. Milestone naming does not authorize publishing the repository. [release-plan.md](docs/design/release-plan.md) records decisions and the next discussion; `website/routes/roadmap.gsx` is the concise pending overview; `website/roadmap/roadmap_catalog.goose` groups short descriptions by release phase using canonical backlog statuses. Pending item proposals stay under `docs/roadmap/Bnnn.md` for filesystem/GitHub review. The website keeps concise roadmap summaries and links backlog keys to GitHub; it does not compile individual proposal pages or embed design documents. The source producer observes canonical backlog status without exporting private proposal/design prose. `/roadmap/details` is retired; its R01–R24 source remains filesystem-only at `docs/design/archive/roadmap-details-retired.gsx`. Keep its B-number references consistent with `docs/design/burndown.md` and close gates using application evidence. Detailed preview criteria remain proposals until agreed. Production readiness and full Solid 2.0 functionality remain separate targets; recording requirements does not authorize implementing them all.

The Goose-written browser binding generator is `packages/compiler/bindings.goose`, launched by `scripts/gbind`; consult [browser-bindings.md](docs/design/browser-bindings.md). It reads the pinned raw Webref inputs in `bindings/idl` and a selection policy, emitting ordinary Goose and matched JavaScript metadata/runtime. Current ABI is browser-bindings-v1, wasm32, with a generated schema handshake. Preserve scoped monotonic handles, checked nullable/scalar/text results, UTF-8/ByteString rules, explicit 512-byte diagnostic truncation, listener cleanup and borrowed-event expiry. Callbacks use an explicit typed dispatcher because Goose function values cannot escape; reject reentry and poison the host after a Wasm callback trap. Text-Promise polling is raw interop, not a B003 adapter or GSX async lowering. Existing benchmark/site bridges are separate. Run `npm run test:bindings` (24 browser + 16 CLI checks); it shares fixed test port 5589 sequentially with site checks. Unsupported selected definitions must fail rather than inventing signatures; the 23-operation default is not full WebIDL/browser coverage. Generated build outputs are not authoring sources.

- Maintain [burndown.md](docs/design/burndown.md) as the durable feature/work backlog. When Toby asks to add a feature or idea, record it promptly even while another task is active. Append a stable ID; preserve existing IDs and completed history. Check for duplicates and update the existing item when appropriate.
- Keep the backlog, documentation, website Features page and website Roadmap in sync with every functionality change. In the same change, update the relevant backlog items and user-facing docs, then record what works and what remains open in the Features and Roadmap catalogs. Verify the affected pages in the local preview before calling the work complete.
- A request to put something on the backlog authorizes recording it, not starting its implementation. Continue the active task. Direct requests to implement a feature still authorize implementation.
- When Toby asks to pick up work from the burndown, select the highest-priority actionable item unless he specifies an item or scope. Respect dependencies and explicitly deferred items. Mark the selected item in progress, implement and verify it, then record completion and evidence. Do not interpret an unspecified pickup request as authorization to implement every item indefinitely.
- At each completion, identify the next proposed backlog item (stable ID, title and brief scope) so Toby can review it before a subsequent pickup. Do not start it automatically; proceed when Toby asks to continue or explicitly authorizes that item.
- Write answers to [responses.md](docs/design/responses.md) only when Toby explicitly requests it, for example “answer in responses.md.” Do not automatically log ordinary conversation or questions received during other work. For requested entries, include the question, date, answer and useful evidence/file links. Preserve earlier answers; label later corrections rather than silently rewriting historical answers.
- New messages normally steer the active task; preserve that task while incorporating additions/questions. When an explicitly requested response-log entry needs investigation, mark it pending and complete it after investigating; do not invent an answer to fill the log.
- Read the backlog and relevant response history when resuming work. Keep these files concise and distinguish tested capabilities, planned features and deferred feasibility questions.

## Governing design

Track the ongoing Par design discussions and decisions in [par-design-discussion.md](docs/design/par-design-discussion.md). Update the current topic, open questions and agreed decisions as discussions progress; proposals are not accepted features or implementation authorization.

Maintain [par-adoption-review.md](docs/design/par-adoption-review.md) at relevant async-pipeline, chunk-stream, streaming-SSR and representative-app milestones. Record evidence about adopted ideas and reconsider deferred ones against observed problems. Do not treat provisional decisions as permanent or describe selected-but-unimplemented features as working. Reviews do not authorize implementing deferred features or a broad redesign.

The main goals are faster builds than Rust, faster reactive browser execution than SolidJS/Svelte/Vue, easier LLM authoring than Rust without repeated lifetime-repair builds, and memory safety without a large runtime or GC. These are targets to validate, not achieved guarantees. Use a native Goose backend and Goose-compiled browser Wasm. SolidJS and Leptos are inspirations and sources of guidance toward those goals. Solid 2.0 is the functionality and high-level API reference; Leptos informs Wasm-specific engineering. Start with GSX, `signal` declarations and bare reads. The compiler itself is written in Goose. Consult [solid-compatibility.md](docs/design/solid-compatibility.md) and [design-and-plan.md](docs/design/design-and-plan.md) for scope and known gaps.

Do not reintroduce APIs removed by Solid 2.0. Consult the explicit exclusions in the compatibility ledger and verify the current migration guide before implementing a related API. Internal task/resource mechanics do not justify exposing a legacy `createResource` authoring model.

Treat static types and packages/compiler/lint guardrails as an agent-authoring design assertion: prioritize fast, thorough feedback with source locations, clear rules and actionable supported fixes. Broader diagnostics/linting remain B084 work; do not present the assertion as measured agent productivity or complete static verification.

Keep the language and first-party API surface minimal: prefer one canonical way per task; add a second only for a justified distinct need. Do not accumulate equivalent syntaxes or migration compatibility modes. Treat ordinary CSS as the chosen approach for concise agent authoring; no CSS-versus-Tailwind trial is required to adopt it. Browser correctness/performance validation and broader B033 agent trials remain separate. Standard CSS is the canonical styling language; Less, Sass and SCSS are excluded, including optional first-party integrations. Migrate existing preprocessor styles to CSS. Component CSS colocation/scoping remains design work under B092. B092 now favors static stylesheet definitions with reactive semantic class changes and normal CSS combinators, pseudo-classes, inheritance and cascade; do not flatten authoring into utility-class lists or claim selector structure alone improves browser performance. Cross-component scope and continuous dynamic style values remain open.

Canonical reactive syntax is `signal count = 0`, `signal doubled = count * 2`, and `signal local = untrack(prop)` for an independent seed. Effects use Goose-style trailing blocks: `effect(doubled) { value => print(value); }`. The compiler infers source versus read-only derivation from tracked dependencies. Scalar writes now stage, ordinary reads remain committed, and browser microtasks atomically commit sources/memos before DOM/effects. Compound targets/updater parameters use queued values; explicit RHS names remain committed. Event `flush()` publishes immediately; event-expression `latest(...)` previews without publishing. See [reactive-scheduling.md](docs/design/reactive-scheduling.md). Synchronous effects now support selected ordinary Goose helpers, bounded string triggers and scalar-handle cleanup; general captures/async cleanup remain pending; async held frames, callback-form flush scopes and async-view latest are not full 2.0 conformance yet.

The separate owned event-stream library is `packages/runtime/streams/streams.goose`; consult [stream-runtime.md](docs/design/stream-runtime.md). It supplies a bounded scalar/tuple first slice with native/Wasm tests and browser timer capability, not GSX async/stream lowering or a general `Stream<T>` implementation. Preserve equal stream events and explicit buffering/cancellation rules rather than applying signal equality suppression to event occurrences.

The general typed task API (B003) is `packages/runtime/tasks/async_tasks.goose`; consult [task-api.md](docs/design/task-api.md). Use its scope-owned `Store<T>`, opaque `Task<T>`, structured outcomes, joins/deadlines/cancellation and generation-safe result storage for B004. The old handwritten pair/graph prototypes were retired; their history and evidence remain in Git/results. Use current typed-task and generated-owner fixtures rather than restoring those applications. Browser/native HTTP examples already exercise the shared typed model. The separate bounded scalar async-function and single-owner async signal profiles are described below; general async UI boundaries remain pending. Do not introduce a separate `createResource` authoring model.

B004 now has a separate scalar function-lowering slice: [async-compiler.md](docs/design/async-compiler.md), `packages/compiler/async.goose`, and `packages/runtime/tasks/async_frames.goose`. `--async --support CAPABILITIES.goose` reuses the shared expression AST and canonical B003 package to generate function frames. It supports zero to four i64/bool parameters and scalar/bounded string/flat-record results for async functions (pure helpers retain scalar results) (external adapters remain i64-to-i64 and the standalone browser entry keeps one i64 parameter), independent/dependent calls, explicit await, ordinary if barriers, short-circuiting, pure scalar helpers and owned root completion/cancellation. `extern async fn` is a provisional capability-binding form; the host adapter is ordinary Goose. The separate `--async-view` profile connects these functions to scalar signals in one static component; it does not implement dynamic reactive ownership, UI boundaries, shared tasks or local/typed async recovery. Native and Wasm must use one canonical task package; avoid copied namespace/type definitions. Build with `scripts/build-async.py` or the reactor build; run `npm test -- --async-only`, site previews and `scripts/check-async-sanitizers.py`. Keep new capability examples in the explorer.

The first async signal/component bridge is documented in [async-signals.md](docs/design/async-signals.md), emitted by `packages/compiler/async_view.goose`, with source `examples/async/Signals.gsx` and `/examples/async-signals`. `--async-view --functions FUNCTIONS.gsx --support CAPABILITIES.goose` supports one static scalar owner and up to four async signals. Initial native SSR waits nonblockingly for a completed validated image; browser resumption does not refetch. Refresh holds the previous sources/results/memos and retained write queue until coherent publication; preserve stale-generation rejection, cancellation draining before frame reuse, newer unflushed writes and DOM-before-effects. Source-only latest is supported; async-dependent latest/untrack, event-source flush and dynamic children are rejected. No Loading/Errored/Reveal or streaming SSR is supplied. Run `scripts/build-async-signals.py`, `npm test -- --async-signals-only` and the shared async sanitizer script. Manifest format 5/schema include functions and capability source. The client uses the same lazy task host capabilities as other demos; keep application semantics in generated Goose.

The first keyed GSX slice (B010) is documented in [keyed-rendering.md](docs/design/keyed-rendering.md), with runnable source `examples/reactivity/examples/KeyedUsers.gsx`. It supports scalar integer/boolean records, bounded record collections, read-only live record props and `For each={users} keyed={userKey}` with a named live child block. Whole-record item tracking, retained local state/DOM and generation-checked events are implemented. Eight slots per list count toward the 63-field page bound; row templates are specialized into those slots. Nested lists, arbitrary key/helper functions, strings/reference fields, writable field paths/draft APIs and async producers remain unsupported. Preserve staged commits, source/child authority, per-list key scope and stale-generation rejection. Do not equate this bounded synchronous ownership slice with B054 async output scopes or full store/field tracking. Run `npm test -- --keyed-only`; `scripts/check-keyed-sanitizers.py` validates native generated state.

The first component output runtime (B054) is `packages/runtime/output/regions.goose`; consult [region-runtime.md](docs/design/region-runtime.md). `ComponentInstance` owns state, `OutputHandle` identifies it, and `output(...)` is the generic factory. These are not Goose memory regions/arenas; the module/path and `/regions` URL retain their historical names. It supplies scoped identities, generic explicit frame initialization/service, typed child streams, bounded output with reserved progress credit, generation-safe I/O permits and fair wakeups. Its HTML interpreter supplies shared-deadline slots and nested patch framing; `/regions` is a real browser HTTP demo. Explicit producer frames are handwritten, not GSX async lowering or native streaming HTTP SSR. Reuse these foundations in B004/B020; preserve the distinction between initial producer EOF, child completion and scope disposal. Backpressure must bound admission and buffer/patch assembly, not merely queue length.

The first B016 server-function slice is documented in [server-functions.md](docs/design/server-functions.md). `--async-view --functions SHARED.gsx --server-functions SERVER.gsx --support NATIVE.goose` emits separate native and browser function/model/owner modules plus a generated RPC registry/dispatcher. Only `server async fn` declarations in the server input are public; private helpers/capabilities are forbidden from shared/component code, and shared external capabilities are rejected in this profile to prevent importing the native adapter into Wasm. Zero to four i64/bool arguments and scalar/bounded string/flat-record results use strict generated codecs (manifest format 4 / typed-server-functions-v4): decimal integers, exact true/false tokens and schema-ordered byte-counted rich results, versioned endpoint schema and stable function identity. SSR calls in process; the public `/server-functions` demo uses a controlled HTTP lookup, not a database. The transport permits bounded Content-Length POST only under `/_gsx/rpc/`, with explicit loopback origin/header checks and no-store responses. General auth/context, mutations, nested/collection/parameter codecs, rich errors, streams and production POST remain pending. Reuse B003 cancellation/coherent owner semantics; do not weaken private-code separation or treat endpoint IDs as credentials. Build with `scripts/build-server-functions.py` or reactor build; run `npm test -- --server-functions-only`, the normal suite and the sanitized reactor variant. Keep the actual server source/example and keyword highlighting current. Bump the wire/schema version when codec or incompatible frame semantics change. Internal boolean cells remain canonical 0/1, with signature checks on generated host entries and typed response decoding by the dispatched task. Generated wire completion must reject internal/deferred and undispatched tokens.

The owned async result extension is documented in [async-values.md](docs/design/async-values.md), with source `examples/async_records` and `/examples/async-records`. Defined async functions additionally return bounded UTF-8 strings or shared flat records. Shared type declarations live in --functions; parameters and synchronous helpers remain scalar. `packages/runtime/tasks/async_values.goose` supplies 64 program-local payload objects, an 8 KiB text arena and self-contained 256-byte state strings; record fields are at most eight i64/bool/string values. Preserve strict UTF-8/canonical-tail checks, full ordered record-shape IDs, v4 manifest/schema agreement and all-or-fail result decoding. Copy owned successful results into state before reusing job programs. Owner job arrays use the declared signal count (up to four); the four-job fixture and repeated-refresh memory tests guard Wasm stack/allocation regressions. No general strings, nested/collection results, rich parameters/errors or variable-size resumption are claimed. Run `scripts/build-record-functions.py`, `npm test -- --record-functions-only`, shared async sanitizers and the instrumented reactor harness. Keep the matching source-backed example/public checklist current.

B059 formatting is implemented in `packages/formatting/formatter.goose` / `tools/format.goose`, launched by `scripts/gsxfmt`; see [formatting.md](docs/design/formatting.md). Preserve tokens, literal/comment bytes and compiler-normalized template text, verify output stability before writes, and retain independent owned input snapshots while manipulating the shared text arena. This is structural formatting, not full syntax/type validation. The VS Code 0.0.2 adapter registers only GSX, requires workspace trust, sends unsaved text through stdin without a shell, and rejects stale/cancelled/failed output. Package the two runtime `.cjs` files with executable VSIX metadata; do not ship test/dev dependencies. `scripts/check-formatter.py` is in the normal suite; run its sanitizer variant and `npm test --prefix editors/vscode` when changing formatting. The tooling example is code-only at `/examples/formatting`. Native Goose formatting stays with upstream Goose.

The B001 first documentation slice is `tools/doctest.goose` / `scripts/gsdoc`; consult [documentation-testing.md](docs/design/documentation-testing.md). Goose owns extraction, explicit context, process plans and verdicts; Python only supplies process capture/publication. Site snippets are authored in `website/snippets`, registered in `docs/examples.json` and generated into verified display components during `scripts/build-site.py`. The live landing Counter and its code view must come from the same source. Do not reintroduce handwritten code copies. Selected documentation/comment/inline sources must classify examples as compile/run/reject/skip with reasons for skips. Run `npm test -- --docs-only` and `scripts/check-doc-sanitizers.py` for extractor/verifier changes; site build/browser checks cover publication, exact source and live behavior. Coverage remains selected; broader UI test associations are not implemented. Gandr is the selected project name; GSX and upstream Goose attribution remain. Preserve archived benchmark artifacts and existing compatibility identifiers when updating visible branding.

B027 now records deployment-environment requirements in [deployment-environments.md](docs/design/deployment-environments.md): initial target families are Cloudflare Workers, server-side Wasm with a specified ABI/runtime and native executables. This is planning, not implemented adapters or adoption of Vite. Keep browser/server targets distinct from host profiles, preserve Goose application semantics and diagnose unsupported host capabilities. Do not assume browser Wasm runs unchanged under WASI or native libuv runs in Workers. Cloudflare ordinary Wasm instantiation currently requires precompiled modules; B094 playground execution remains separately deferred.

B098–B100 record Markdown pages through GSX templates, general shared application libraries/imports and per-route SSR/SSG with direct host static routing; see [content-and-rendering.md](docs/design/content-and-rendering.md). Static Markdown templates now have a working first slice; general libraries, content catalogs and SSG remain queued. The children-parameter slot direction is accepted (B011); Markdown frontmatter must be available as typed layout input with build-time missing/invalid required-field diagnostics (B098). Folder Markdown collections must also expose typed page metadata/route descriptors for indexes and sidebars, generated from canonical content discovery; enumerating the catalog must not render/start every page. Each matched page retains its layout chain. The static content profile specifies Children/metadata parameter spelling; general runtime metadata and catalog APIs remain open. Direct-member collection defaults, explicit nested selection and optional ordering are accepted design. Current no-Wasm documentation still uses the reactor. Preserve single-source checked examples, independent rendering/interactivity choices, host capability boundaries and explicit static/dynamic/RPC route precedence when designing these features.

Solid-style named index pages are now implemented: `blog/(blog).gsx` → `/blog`, with descriptive labels and duplicate-URL rejection; existing `index.gsx` support remains. Keep named index pages separate from pathless directory groups and layout files. The planned layout convention now follows Solid: matching sibling files/directories (docs.gsx wraps docs/), superseding the earlier +layout.gsx choice. Compose Markdown/GSX descendant layouts outer-to-inner; distinguish a layout branch plus named index child from duplicate leaf routes. Root-shell/pathless-layout declarations remain open. Prefer Solid routing conventions, consult TanStack for stronger routing/type-safety/navigation alternatives, then Leptos; avoid Svelte-specific conventions unless those references leave a concrete gap. Static Markdown layouts are now implemented; general GSX/async layout composition remains pending. B096 Source views expose the actual Markdown/layout chain, while semantic component navigation must eventually expose the actual Markdown/GSX layout chain and referenced components/shared modules for the current route, generated from build provenance with exact public source assets. See [content-and-rendering.md](docs/design/content-and-rendering.md).

Design/specification Markdown lives in `docs/design/` (root README/AGENTS remain entry points; executable docs stay in docs/). Update references there and retain immutable historical result/provenance paths. B098/B017 now have a static Markdown slice: `packages/compiler/content.goose` uses the shared AST, matched GSX layout chains, required string frontmatter, one children placement, named indexes and source-backed example directives. See [contract](docs/design/markdown-content.md). General GSX/async children, content catalogs, rich YAML and SSG remain unsupported. The site migrates only routing/Leptos prose; /examples/markdown is source-backed. Route Source links show compiled authored Markdown/template snapshots; clickable component definitions remain pending. Run content tests/sanitizers and normal website/explorer checks. The supplied `website/public/logo.png` is served unchanged as `/logo.png` and used in navigation/hero/favicon.

B004 zero-argument extension: defined async functions/pure helpers and typed server functions accept empty parameter lists through existing owned frames. `signal application = loadApplicationName();` runs once per owner, waits for owned work and resumes without refetch; ready zero-dependency values survive unrelated source changes. Nonempty constant-only async signal calls still reject, and no refresh/retry API is supplied. External capability adapters and the standalone diagnostic entry retain one i64 parameter. RPC zero-argument requests require exactly empty bodies; generated browser request packets still carry the URL/body separator. v4 nonempty codecs are unchanged; full signature/schema identity protects builds. The native/Wasm fixture is examples/async/ZeroArguments.gsx and its source-backed explorer is /examples/zero-arguments; server-functions demonstrates the live owned text signal.

B088 documentation uses curated Learn/Reference groups in website/components.gsx, native document outline/active-navigation generation in website/host/docs_navigation.goose (owned by the website host), and generic scroll measurements in packages/browser/site-chrome.js. Docs remain native/no application Wasm. Source-backed snippets and real Markdown/template provenance are required. Run --docs-navigation-only, its native sanitizer check and the site suite for changes; never reuse Solid scroll code. Missing features get implementation plus future documentation tasks in the B104 coverage matrix, not speculative published guides. /benchmarks is the comparison, /benchmarks/history is the run archive, and /performance is a compatibility entry. Preserve raw data URLs/artifacts and do not rerun measurements for presentation changes. B106 is a deferred discussion inventory of Svelte add-ons/editor tooling; B107 queues public syntax/VSIX downloads/distribution of the existing private extension.

Core build/run commands are Node-free: make build / make run (or direct Python scripts / build/reactor). Root package.json is optional Node test tooling only; do not add runtime/server startup wrappers there. User explicitly accepts Node for tests/benchmarks/editor tooling. Goose native builds use a discovered supported C compiler or explicit --cc/GOOSE_CC; Make is a convenience, not a Goose dependency.

The B013 default-profile record draft slice is described in [store-updates.md](docs/design/store-updates.md): `update(source) { draft => draft.field = ...; }` supports writable flat integer/boolean records, queued seeds, committed ordinary reads and one staged replacement. Preserve lexical draft ownership, no suspension/escape/nested updates and explicit unsupported async-view/latest behavior. Run `npm test -- --stores-only`. This does not implement nested/general stores or field tracking.

B111/B112/B113/B116 publish completed-only categorized Features, the canonical detailed B-ID inventory inside `/roadmap`, verified terminal Output for three native Goose examples, lazy content-hashed feature details and the complete browser-persistent ToDo project. See [public-status.md](docs/design/public-status.md), `tools/capabilities.goose`, `tools/examples.goose` and `examples/apps/todo/README.md`. Build snapshots, exact source/output receipts and app artifact hashes must agree; details are preloaded allowlisted assets, fetched only when expanded, with no-JavaScript direct links. Do not describe the website behavior as a language fragment API or SSG. The ToDo collection extension supports synchronous seed helpers, scoped delegated input and one synchronous collection effect after DOM publication, with no-op/filter suppression. Its optional host capabilities do not change existing benchmark imports. No database, collection SSR, general effects/forms or full B022/B013 completion is claimed. Run capability-generator, project/output receipts, ToDo capability/application and normal site checks after changes; keep tests on reserved ports.

B082 has two bounded slices: `make dist` / `scripts/package-dist.py` packages a relocatable native website under build/dist (compatible host libc/libm/libuv required), and the Goose-written `packages/cli/gandr.goose` / `scripts/gandr` supplies --help, --version and read-only doctor diagnostics. The shell supplies probes; Goose classifies actual version/host results. First CLI launch may compile build/gandr; it does not install or download tools. Follow [distribution](docs/design/distribution.md) and [CLI](docs/design/developer-cli.md) contracts. Run `python3 tests/doctor.py` and `make test-dist` (5590 sequentially with ToDo). Packaging may replace only recognized bundle directories below build, must reject input overlap/symlinks, preserve licenses and detect copying races. Keep package-manager selection open; [Pixi/mise/uv evaluation](docs/design/toolchain-management.md) is research, not adoption. Full installation/scaffolding and toolchain distribution remain B082 work.

The draft Learn/Reference pages share the actual compile-checked StoreUpdate.gsx through docs/examples.json rather than pasted code; the ToDo guide links its real project. New supported-slice topics must retain compiler/profile bounds. The current docs inventory is 36 pages; update navigation/publication checks with actual additions.


B082 now adds the Goose-parsed external `new/check/build/dev` workflow for the
bounded resumable profile, with canonical Minimal.gsx, generated native SSR host
and browser Wasm under the project's build/gandr. `dev` builds once on 5590;
watching/state-preserving replacement is B120, not implemented. B045's four
conservative content-verified stages preserve valid no-op outputs; metadata is
atomic but failed-stage artifacts are not transactionally restored. Include the
actual compiler executable and declared toolchain/stdlib roots in cache keys;
reject generated build symlinks before staging. See developer-cli.md and
incremental-builds.md. Optional tools/environments/pixi has a successful locked
Linux toolchain/starter proof, not mandatory adoption or clean-machine compiler
installation.

B011's static typed fn(i64) callback props are compiler-specialized, with
owner-bound staged source assignments, declaration-order captures and forwarding.
Multiple static owners remain isolated. Keyed/async/collection callback props,
escaping closures and general context/children APIs remain unsupported. See
component-callbacks.md; run --callbacks-only and the source-backed site preview.

Selected B001 explorer receipts share tools/verification/example_evidence/example_evidence.goose between
the CLI and publisher. Rehash source/artifacts/host/harness and require exact
passed test identities/target/profile/source agreement before publication;
wasm-host callbacks are distinct from wasm-browser starter evidence. Missing
selected receipts remain explicitly unlinked; existing invalid receipts fail.
Run --verification-only after generating canonical docs/callback/starter evidence;
normal npm test includes these checks. Broader historical coverage remains open.

Application-wide state requirements and URL-backed reactive values are recorded
in docs/design/application-state.md under existing B011/B013/B014/B017/B034.
Keep current Solid 2.0 async graph/boundary/action direction; consult TanStack for
typed URL state, shared data identity, preload/cache and mutation coordination,
without restoring createResource. URL state should have one router-owned
reactive authority with explicit history policy. Exact API syntax is unselected;
these are requirements, not working typed routing or shared-cache claims.


December 11 autonomous pass: Toby explicitly authorizes continued priority-ordered
pickup with a few subagents while away. Keep deferred/design-discussion items
parked and preserve source/test evidence. The original batch's history failure
was a commit/layout test race; visible-page readiness now passes32 checks.
B002 now uses canonical `flush() { ... }` trailing blocks, nested synchronous
drains and committed inner reads; return-valued callbacks/onFlush remain open.
B047 adds bounded per-event delay with deadline-respecting completion and actual
native/Wasm/browser/sanitizer coverage. B051 static async call cycles report
named paths/source locations, not runtime deadlock proofs.

B012 now has default-profile static checkbox changes and checked property
bindings; see dom-forms.md. The checked payload is strictly0/1, with -1 reserved
for missing native payload. Reject wrong-kind/invalid events before mutation.
Do not suppress authoritative Goose property commands using the original SSR
attribute or a JavaScript user-changed flag. Initial activation and unrelated
publications preserve DOM edits through the normal dependency masks; replay or
adoption of preactivation events remains B021. Keyed/async/collection checkbox
handlers and text/general forms are unsupported. Source is
examples/reactivity/examples/Checkbox.gsx; run --checkbox-only.

B004 now permits multiple statically expanded components under ONE page-wide
async owner, superseding the earlier single-instance restriction. Four async
signals and63 fields are page totals. This supplies no independent child
lifetime/disposal, dynamic children, streaming or per-child Loading/Reveal.
Source is examples/async/StaticComponents.gsx; scripts/build-static-async.py
specializes the existing authored HTTP adapter and --static-components-only
checks native/Wasm ownership and resumption. Preserve whole-page publication.

Multi-file example Code views use a filename button group driven by one GSX
sourceFile signal; tools/examples.goose renders each actual file exactly once,
with the primary source initially selected. Keep exact code/source hashes,
keyboard/mobile checks and file selection across Preview. Use the shared viewer
for future project entries rather than reintroducing disclosure arrows.


December 11 follow-up: B009/B011 supports read-only bool component props and
static fn(bool) callbacks in the existing generic callback parameter syntax.
Signature checks must compare actual local/forwarded argument types, not just
opaque CALLBACK_TYPE. BoolCallbacks.gsx repeats the same Owner component twice;
keep native/Wasm byte parity, staged invalid-payload guards and browser tests.
Callbacks remain compiler-specialized; keyed/async/collection callbacks are
unsupported. Run --bool-callbacks-only and the source-backed explorer.

B004 explicit refresh(target) is a staged fire-and-forget event action for a
statically resolved async signal. Flush consumes transient refresh intent with
queued source writes; service must not discard it on an intervening completion.
Invalidate/cancel/drain transitive dependent async work and memo readiness,
preserve unrelated jobs/results and validate raw targets before mutations.
Returned refresh promises, affects and general UI boundaries remain pending.
The raw refresh export is immediate interop, not another authoring syntax.
See async-signals.md and --refresh-only; real browser checks use /refresh-async
through /examples/async-refresh. Keep its distinct capability namespace and
specialize the one authored native server adapter.

B107 private editor website downloads use scripts/package-vscode.py and the
Goose template website/host/editor_downloads.goose.in. Preserve reproducible ZIP
metadata, source/archive validation, exact manifest and startup hash checks,
explicit download allowlists and MIME/size bounds. Native reactor roots must
register the sha256 source package. Include selected bytes in native bundles.
Current extension is 0.0.4; Marketplace/Open VSX/signing and LSP remain pending.
Run tests/vscode_downloads.py, editor tests and site/distribution byte checks.


B045 bootstrap safety now uses scripts/compiler_bootstrap.py for all nine Goose
launchers. Keep content/command/tool/helper freshness and exact output hashes,
per-output POSIX locks, unique temporary directories and atomic executable
publication. Never execute the tool while holding its bootstrap lock. Reject
symlinked/nonregular paths; SIGINT/SIGTERM must stop owned process groups and
clean temporary outputs. Executable replacement is the commit point; metadata
failure afterward leaves a valid new executable and forces a subsequent rebuild.
This is not general stage-output rollback or full import dependency discovery.
Preserve cwd/environment/argv/runtime-prefix and formatter-stdin behavior; run
--bootstrap-only plus affected tool, cache, starter and publication checks.


December 11 B001 extension: canonical Goose profile plans in
tools/verification/profile_plan/profile_plan.goose drive BoolCallbacks and async-refresh builders,
pre/post input markers, tests and v2 publication validation. See
[example-input-verification.md](docs/design/example-input-verification.md).
Do not treat a marker as passed test evidence. Preserve required artifact/test
sets and independently revalidate the declared footprint. v1 receipts remain
limited; the two canonical catalog targets require v2 if evidence exists.
Run npm test -- --source-inputs-only and actual bool-callback/refresh harnesses;
tests/source_input_receipts.py --sanitize checks the composed native validator.

B084's first CLI slice supports --diagnostics text|json. JSON stdout contains
one fail-fast format:1 error; successful compiler messages are suppressed while
bootstrap logs remain stderr. Locations are known parser positions or null,
with Unicode-codepoint columns. Three conservative hints do not imply full
semantic source maps, lint coverage, recovery, LSP or stable diagnostic codes.
See docs/design/diagnostics.md; run npm test -- --diagnostics-only.


December 11 workflow update from Toby: while developing a feature and its
examples/documentation, prefer focused compiler, example and affected-page
checks. Defer full npm test and broad integration sweeps until review/agreement;
do not repeatedly run the whole suite during iteration. B104 is now the active
pickup: detailed current Solid Learn/Reference coverage, missing feature/docs
mapping, then small reviewable feature/example/documentation increments.


Goose-derived documentation and examples must include a visible source link and
an explicit notice saying the material was taken or adapted from that Goose
page. Preserve applicable Apache-2.0 copyright/license notices. Credit must be
present where the material is displayed, including independently reachable
example pages; a distant global credit is insufficient. Summaries may use Gandr
wording, but must distinguish upstream capabilities and measurements from the
installed Goose version and Gandr implementation.

B007/B004 static child ownership uses packages/compiler/async_owners.goose and
packages/runtime/tasks/component_scopes.goose for multi-instance async-view programs.
Consult docs/design/independent-async-children.md. Preserve same-flush/shared-input
coherence, disjoint progress, cancellation draining, retired computation/event/
effect/binding suppression and cross-owner handle checks. Retirement is lifecycle
interop, not dynamic mounting, DOM removal, slot reuse, shared caching or boundaries.
The schema includes static-component-owners-v1; manifest componentOwnership is 1.
Use npm test -- --independent-children-only plus the affected page checks while
full-project tests remain deferred for Toby review.

Conditional async-view GSX uses Show when={synchronousBoolean} with one component
child and at most eight nonnested branches. See docs/design/conditional-children.md.
The compiler controls active masks, seeds and fresh lifetime generations; the
bridge only inserts/removes between generated comment anchors. Preserve hidden
computation suppression, no-refetch hidden/visible resumption, coherent mount
publication, cancellation-before-reuse and generation-scoped DOM events. The
conditional ABI is manifest format 6/componentOwnership 2 with its own schema
marker; ordinary static async images keep their earlier format. Fallback/nested
Show/async selectors/conditional head/keyed combinations remain rejected.
Use --conditional-children-only and affected browser checks; full suite deferred.

Teaching documentation/examples should omit class/id attributes unless the
lesson demonstrates styling or the attribute is necessary for behavior or
accessibility. Keep presentation in shared ordinary CSS/host wrappers and keep
displayed source identical to the actual compiled file. Full application Samples
are different: retain complete source, markup, styles and build configuration.
ToDo and future complete applications belong in the Samples section; B121 tracks
teaching cleanup and B113 tracks full sample presentation/downloads.

B005/B122 first Loading slice is documented in docs/design/loading-boundaries.md
and generated by packages/compiler/loading_emit.goose. Use `Loading` with one child
owning its async signals and a static intrinsic HTML fallback. Preserve eager
work, first-readiness gating, retained refresh, DOM-before-effects, coherent
shared inputs and fresh conditional remount generations. Manifest format 7 /
async-view-loading-v1 / ownership 3 is separate from non-Loading formats 5/6.
Renderable fallback views are not resumable: native SSR still waits for a
complete valid image. Nested programs use format 8 / async-view-loading-v2 /
ownership 4 with explicit parent/ancestor metadata; fields belong to their nearest
boundary, and visible effects/events/bindings require all ancestors. Range
materialization is separate from readiness; never place a missing inner range.
Preserve eager work, coherent refresh and scope restoration after nested lowering.
Reject external async props, richer
fallbacks, on/reset, dynamic heads and Show/For inside Loading. The B005 parent
remains partial; do not claim Errored/Reveal/isPending or streaming SSR.
The shared job-draining loop must service reusable earlier slots before returning
a later sibling work item, or it loses their wakeup. Test both owner profiles.
Use `npm test -- --loading-only` and tests/loading_browser.mjs; defer full suite.

B052/B124 internal failure foundation: packages/runtime/tasks/failure_scopes.goose is
passive per-job state over canonical tasks/component lifetimes; compiler hooks
are in failure_emit.goose and both async owner profiles. Use checked owned
FailureInfo separately from private q::Error. Default projection never copies
private code/origin; explicit safe(...) validates bytes, not secret content.
Reset authority binds state identity/component generation/attempt. Revoke it at
invalidation, before cancellation drains; clear public bytes on recovery/disposal.
No independent mutable copies of a live State. Failure metadata is ephemeral
Owner/Job state, not resumable State images (ownedFailures:1/source marker).
Errored syntax/rendering, error images/RPC codecs and local frame recovery remain
pending. See docs/design/failure-runtime.md; npm test -- --failures-only plus
Loading checks, source-backed example and affected publication. Keep full suite
deferred. Whole-file Goose documentation snippets compile at their canonical
source path to retain relative imports; wrapped/fenced cases use generated input.


B125 adds one bounded compiler-generated Errored boundary per async-view page;
consult [errored-boundaries.md](docs/design/errored-boundaries.md). Its named pure
fallback takes `FailureInfo` and `reset: fn()`, with reset-only handlers and safe
projected text. Preserve scoped reset generations, retry fallback retention,
local state, independent sibling work and rollback of unpublished stale error
metadata. Completed error images resume without I/O; pending images reject.
Manifest format 9 / async-view-errored-v1 / ownership 5 is separate from Loading
and legacy formats. No Show/For on that page, nested error escalation, rich RPC
error/server-function integration, general local catch or streaming is supplied.
Run `npm test -- --errored-only` and `node tests/errored_browser.mjs` against the
reserved local preview. `Example…Source` code components are generated from the
actual catalog file and may be embedded in Markdown; do not duplicate that code.

The canonical checkout is now `/home/toby/dev/gandr`; see [project-renaming.md](docs/design/project-renaming.md). Current compiler launchers use `GANDR_PROJECT_ROOT` and editor packaging uses `gandr.gsx`. Preserve historical names/paths only in immutable evidence, the original registration patch and explicit migration aliases.


B126 implements the bounded Reveal profile; consult
[reveal-boundaries.md](docs/design/reveal-boundaries.md). Direct Loading slots use
literal sequential/together/natural policy and optional collapsed sequential
tails. Work remains eager. Publication uses existing flags/readiness, committed
field/source comparisons, queued-write barriers and conditional generations;
do not turn reveal order into task-dispatch order or wait for every nested
Loading descendant. Whole-group Show removal/remount resets order and cancels
old work. The client separately tracks fallback visibility because a collapsed
frontier can change without changing that slot's content flag. Preserve
DOM-before-effects and completed-only SSR/resumption. Format 10 /
async-view-reveal-v1 / ownership 6; older profile formats remain unchanged.
Nested Reveal/composite slots, keyed/dynamic registration, Errored/server-function
composition and streaming remain pending. Run `npm test -- --reveal-only` plus
`node tests/reveal_browser.mjs` against port 5575; broader suite remains deferred.

B127 extends the Reveal comparison to three groups of four matching items, with
independent keyed Show resets and Reset all. The Reveal profile permits sixteen
async signals and Loading boundaries; other profiles retain four/eight limits.
Literal `Show keyed={true}` accepts synchronous bool/i64 identities; a truthy
identity change cancels/remounts only its reserved subtree. Keyed profiles use
manifest 11 / ownership 7; Reveal uses async-view-reveal-v2. This is not dynamic
Reveal slot membership. See reveal-boundaries.md and focused comparison tests.

B128 supports direct nested Reveal groups as composite slots. Consult
reveal-boundaries.md and the actual NestedReveal.gsx example. Readiness flows up
(first/all/any for sequential/together/natural) and ancestor permission down;
sequential advances past a composite only at full recursive direct-slot
completion. Loading severs group membership without bypassing its own visibility.
Preserve collapsed composite tails, eager work, coherent retained refresh,
DOM-before-effects and keyed cancellation. Nested format 12 / ownership 8 /
async-view-reveal-v3 has tagged members and parent IDs; flat formats 10/11 stay.
Bounds: eight total groups, eight direct Loading/Reveal slots each, sixteen
async signals/Loading boundaries. Arbitrary component discovery, dynamic slots,
Errored/server-function composition and streaming remain unsupported. Run
--nested-reveal-only and affected Chromium/Firefox checks; keep full suite deferred.

Reveal examples now use 2000/4000/500/1000 ms and opt into a 15000 ms task
budget with --async-timeout-ms. Ordinary builds retain 1000 ms. The option is
checked (1–60000 ms) and contributes to non-default async-view schemas. Native
Reveal adapters alone extend their page/input and backend GET budgets; ordinary
reactor routes and r_get retain 1500 ms. See async-compiler.md, server-architecture.md
and tests/async_timeout.py/.mjs. Preserve matching native/Wasm options.


B129–B132 add direct Loading/Loading, Loading/Reveal, Loading/Errored and
Errored/Reveal composition; consult docs/design/boundary-composition.md.
Loading readiness may count a selected handled error only inside its guarded
fields. Preserve unguarded readiness, lexical error ownership, visibility-gated
reset authority and one-time range materialization when ancestors reveal.
Reveal uses the same effective requirements without marking failed values ready.
One Errored per page remains; Show/For error pages, nested error escalation,
server-function errors and streaming are unsupported. Error-composed programs
use format 13 / async-view-error-composition-v1 / ownership 9; earlier formats
remain separate. Run npm test -- --boundary-composition-only, the boundary
browser harness and receipt mutation checks. Three canonical example profiles
publish v2 receipts only after actual native/Wasm/Chromium/Firefox observations;
keep source plans and served artifacts matched. Full suite/performance remain
separately deferred.


B133–B136 connect static Loading/Errored/Reveal to typed server functions; see
[server-boundaries.md](docs/design/server-boundaries.md). Native SSR invokes
server bodies in process, while generated browser programs use existing v4
RPC codecs. Preserve server-boundary-composition-v1 schema agreement, private
server/capability exclusion, safe coarse failures, generation/visibility-checked
retry and abort-to-native-HTTP cancellation. Existing boundary manifest formats
remain; no new rich-error wire format, nested errors, Show/For error page,
authentication, pending resumption or streaming is supplied. Teaching sources
live in examples/server_boundaries and share the actual server/shared functions
under examples/apps/dashboard. The complete dashboard includes eleven authored
files and a standalone Main.goose/Main.build host on reserved 5590; the site
imports the same generated app and deterministic Backend.goose. It is a checkout
sample, not an independent installer or database-backed production application.
Run npm test -- --server-boundaries-only, the server_boundaries_browser harness
and server_boundary_receipts checks. The four v2 source plans additionally
require native/browser model/task/owner files, RPC registry and (dashboard) the
actual executable; the real browser harness checks source tabs/download and
standalone operation before publishing receipts. package-samples.py now emits
separate exact Todo/dashboard archives and checked Goose asset modules.

Teaching examples and documentation code should contain almost exclusively the
feature being discussed. Omit incidental aria-live attributes unless live
announcements/accessibility are the topic, as well as incidental class/id hooks.
Keep displayed code generated from the actual source; do not hide attributes
only in the source viewer. Complete application samples show their full code.


B137–B140 add bounded owned text: canonical packages/runtime/tasks/owned_text.goose
is re-exported by async_values and embedded by default models. Preserve256-byte
UTF-8/canonical-tail validation, staged writes and semantic equality. Default
owned-text format14 / owned-text-v1 and text-control format15 / text-input-v1
require matching generated models/bridges. Static text/search input and textarea
use value and typed onInput/currentTarget.value; preserve selection, IME,
leading-newline SSR and generation guards. General strings/operators,
keyed/collection controls and full forms remain open. Defined async functions
and helpers accept0–4 mixed i64/bool/string params, captured into owned stores;
extern adapters and helper result restrictions remain. Public string-param
server profiles use registry5/typed-server-functions-v5, versioned URLs and
strict GSXA1 framing (384-byte aggregate body,256 bytes/text). Scalar-only v4
framing stays matched. Internal task request buffers are512 bytes, not the HTTP
limit. The dashboard lookup is deterministic HTTP data, not database/auth.
Consult docs/design/text-values.md. Focused checks: npm test -- --text-only,
text_browser.mjs, server_boundaries_browser.mjs and current profile receipts;
full suite and benchmarks remain deferred for this review increment.

Teaching-code cleanup includes incidental aria-label/aria-labelledby/aria-describedby
as well as aria-live. Keep such attributes only when accessibility is the actual
subject; full apps under examples/apps keep complete markup. Use visible content
or structural test/CSS selectors rather than adding labels solely for test hooks.

B145–B147 nested static Errored extension is documented in docs/design/nested-errored.md.
Multi-boundary pages use manifest16/async-view-errored-v2/ownership10 with up to8
scopes, parent links, isolated FailureInfo/epochs and nearest routing. Preserve
single-boundary layouts. Distinguish direct failure fields from guarded subtree
fields: parent input changes preserve independent child failures; parent reset
retries failed/unfinished descendants. Restore only nearest-owned async failures,
not cancelled descendants. Preserve hidden reset rejection, descendant epoch
invalidation and outer-first range publication. Pure named fallback limits remain;
fallback-thrown escalation, Show/For error pages, rich errors, multi-error RPC
promotion and streaming are not claimed. Run --nested-errors-only plus actual
browser/source-plan/receipt checks. Keep all completion claims tied to evidence.

B148/B149 documentation presentation: complete source-backed live examples use
Goose-generated ExampleNamePlayer components and the same GSX/Wasm tab model as
the explorer. Keep fragments/design-only/native-only snippets plain code/output;
never pair source with a different demo. Players lazy-start one same-origin
iframe and retain it across tabs. The Markdown directive accepts only code roots
or marked Player roots pointing to included code components. Generic clipboard
host controls in site-chrome sit outside pre/code, copy exact textContent and
report failure honestly; clipboard tests stub host capabilities, not system data.

Development priority (Toby, December14): favor breadth-first completion of the
required functional proof of concept and visible working examples. Do not expand
every feature into exhaustive edge-case, boundary-condition, sanitizer or failure
matrices before advancing. Record additional hardening under B150. Fix build
blockers, broken ordinary workflows, data loss and known safety problems, then
run focused end-to-end checks for the actual change. Broaden hardening after the
functional path has been reviewed; do not imply deferred checks passed.

B151–B153 add default static forms (manifest17/forms-v1): single select with
explicit static option values, string radio values with typed onChange and
checked properties, and no-argument form/onSubmit. onSubmit owns local submission
and prevents navigation; native validation runs first. Use ordinary staged signal
writes; no FormData or implicit server mutation. required is a boolean presence
attribute. Radios deliver value only when checked; select SSR marks the matching
option and client updates .value. Keyed/async/collection forms, dynamic/multiple
options, files and reset synchronization remain open. Actual source is
examples/forms/Preferences.gsx; build with build-forms.py and check --forms-only
plus forms_browser.mjs. Follow B150: normal functionality first, no automatic
exhaustive test expansion.

B157–B159 add the separate `--actions` profile: explicit `server action fn`,
event assignment to a scalar source result and `isPending(result)`. See
[server-actions.md](docs/design/server-actions.md). One static component and at
most four result targets use canonical B003 task programs. Copy committed
arguments before pending writes; keep model Writes intact; publish response and
pending together; drain task cancellation work before program reuse and use fresh
scope identities. No action starts during SSR/restore or reactive invalidation.
Private synchronous extern capabilities belong in the server input; materialize
owned text before borrowing byte views. Native/server browser modules remain
separate. Compiler manifest18/actions-v1 and server-actions-v1 state marker must
advance for incompatible ABI/publication changes; existing strict v5 RPC codecs
are reused. The public /server-actions demo validates/stores process-memory data,
not a database/auth solution. --async-view, dynamic/UI boundaries, event flush
scopes, rich action failures, optimistic/revalidation semantics remain open.
Run --actions-only and actual actions_browser.mjs publication checks; keep source
plan/probe artifacts current and do not infer native/Wasm pass from file presence.
The conformance Wasm deliberately contains backend test fixtures; only the separate
public/server-actions.wasm is a delivery artifact. Continue B150 breadth-first.

B160 is a completed source-only c-orm evaluation, not dependency adoption.
[Report](docs/design/c-orm-evaluation.md) records a pinned snapshot, synchronous
fallback/external executor, ownership and cancellation gaps. A worker-backed ORM
adapter and direct SQLite/libpq remain discussion options; no library was built,
installed or integrated by the review. Keep any future experiment separate from
core/compiler source until its package/API boundary is selected.


B163 is the optional extensions/i18n starter: a Goose-written JSON catalog compiler
emits ordinary Goose message functions with explicit Locale plus typed string/
i64/bool arguments. It supports literal/input interpolation only, strict complete
locale catalogs, and caller-owned byte-array results. Run python3 extensions/i18n/check.py
for nine focused native/executed-Wasm/type/catalog checks. The website build
generates its module before the documentation checker and verifies catalog/module
hashes during publication; /examples/i18n uses actual source/catalog tabs and
verified stdout. No Paraglide/React runtime dependency, plural/ICU formatting,
reactive/request locale or GSX integration is supplied; those are B164–B166.


B167 is the optional extensions/auth native session foundation, not application
authentication. It uses Goose OS-backed secure random bytes, a bounded caller-owned
process-memory store, typed session/creation/token-parse results and explicit
expiry/sign-out. Public auth_model data excludes bearer tokens; a separate
public-model Wasm fixture is not a compiler-enforced import firewall. The source
example starts from an explicitly simulated trusted identity. Run python3
extensions/auth/check.py for ten focused checks. Website docs execute that exact
example and publish redacted output; no provider, cookie/CSRF middleware, auth RPC
or persistent account system exists. Toby selects native sessions first; choose
login providers next (B168), then HTTP/reactive integration B169 and durable
storage/policy/release review B170. B083 remains open; do not claim real sign-in
or production authentication from this slice.


B171 adds optional native email/password enrollment and verification in
extensions/auth/providers/email. Account/task logic is Goose; its small C capability
uses libsodium Argon2id 1.3 (two passes, 64 MiB) and libuv workers, not custom
cryptography. Two global jobs and one operation/provider bound admission; copied
credentials and canonical B003 result ownership prevent cancelled/disposed late
commits. Run python3 extensions/auth/check_email.py for nine focused checks.
This Linux proof uses a standalone worker loop, 32 process-memory accounts and
trusted server timestamps. finish/close block for CLI use; do not invoke them in
the HTTP reactor. Email is an account name, not verified inbox ownership. Private
provider results contain server tickets; public auth_model does not. Real source
and verified terminal output are at /examples/email-password. No HTTP login,
cookies, reactive auth, persistence or production review is supplied: B169/B170
remain open, broader account/provider lifecycle keeps B168 partial. The earlier
B167 sessions-only example remains an explicitly simulated trusted-identity fixture.


B172 adds the explicit local auth application adapter under B169: extensions/auth/http,
examples/auth_app and scripts/build-auth.py. Password workers attach to the actual
reactor before provider initialization; synthetic kind-4 events wake its Goose
pump. External worker mode never nests uv_run. Cancel/release dead request tasks
before provider service, retain the native job until completion, and check live
request authority before publishing. Header/cookie response APIs are bounded;
mutations require exact local Origin plus X-Gandr-Auth (direct API) or X-GSX-RPC
(generated actions). Canonical GSXA1 byte-counted codecs carry credentials; only
server-side cookie lookup selects identity. /auth-app renders a fresh safe user-id
image per request with no-store, an empty password and no login on resume.
The scoped development cookie is HttpOnly/SameSite=Strict/Path=/ and deliberately
non-Secure on loopback HTTP; no production TLS/proxy profile is implemented.
The app dispatcher validates generated registry IDs and reuses generated codecs;
private codegen stubs abort if called. This is not general typed auth context
(B173) or durable/production auth (B170). Run extensions/auth/tests/http_flow.py
and http_browser.mjs --publication plus the existing provider checks. The text
input path now also supports email/password; preserve matching compiler/bridge
support and refresh affected canonical source plans/receipts after shared edits.


B177 adds the bounded B173 server-action context slice. In --actions server input,
RequestContext must be the first argument and is native-only: generated public
arity/codecs omit it. Native dispatch calls the host admission hook before
starting work and supplies a request-local handle retained by Program across
suspension. Only user_id/authenticated projections are supported; context cannot
be returned or authored in client/shared functions. The auth demo's protected
action uses generic generated dispatch; provider login/signup/logout still use
the explicit auth adapter. Broader async-read/SSR context and permissions remain
open. Run tests/auth_context.sh (actual generated independent suspended requests,
reverse completion) and extensions/auth/tests/http_browser.mjs --publication, which
also executes real HTTP checks and emits the canonical auth-application v2 receipt.
Its declared source plan includes private worker/transport/context fixture inputs.

B174 extends extensions/i18n with bounded ICU-style string select and integer
plural generation, exact-number precedence and reviewed en/es cardinal rules.
Apostrophes are literal; this is not full ICU. Native and executed Wasm use the
same authored Variants.goose. Run extensions/i18n/check.py and the focused variants
publication harness. Broader locale formatting/reactive locale integration remain
open. B175 adds extensions/db/async: one active native SQLite database, two bounded
libuv jobs, generated schema/SQL metadata, copied inputs/results and canonical
B003 task delivery. Close drains workers; cancellation does not roll back writes.
CLI finish/close are blocking conveniences, not reactor integration. Teaching
AsyncSQLite.goose and separate Conformance.goose both execute in check_async.py.
Site publication records selected SQLite header/library hashes and build-only
dependency environment; no absolute host dependency paths belong in authored
.build files. General ORM/HTTP integration, pooling and persistence remain open.


B178 extends RequestContext to server async reads in --async-view. Public/shared
and server call sites omit the context; native calls inject Program.context,
browser stubs encode only public arity. Transitive context-dependent RPC callers
require host validation. Native contextual owners begin(now, requestHandle),
with the handle kept outside model State and browser owners. Create fresh native
owners per request; native restore is not a request-transfer contract. The local
/auth-reads host validates GET request metadata, marks r_no_store before producing
SSR, and resumes completed public values without refetch. Reload after session
changes: no cross-tab identity synchronization or permission policy is supplied.
Request metadata access is generic, while auth policy remains Goose; duplicate
sensitive headers reject before read-context use. Run tests/context_reads.py and
tests/context_reads_browser.mjs; the latter publishes auth-reads canonical v2
source-plan evidence only after native/live/browser/source assertions. Keep this
profile's build marker current and do not bypass stale receipt rejection.


B075 now bounds benchmark history to eight runs per independently compiled
static document under /benchmarks/history/page/N; /benchmarks/history aliases
page one. The canonical template is website/routes/benchmarks/history.gsx.
The existing Python data publisher inserts validated run fragments; normal Goose
GSX compilation emits models and a generated native history registry. This is
website publication, not general filesystem content collections. Source views
embed exact build-captured generated/template bytes; no runtime source file read.
Keep source/output manifest checks in build-site.py, preserve every run/raw URL,
and run check-framework-benchmark.py plus benchmark_history_browser.mjs (can use
GANDR_HISTORY_ORIGIN for the running preview). Neither command starts timings.


B179 separates optional package documentation from core platform docs. /extensions
lists replaceable first-party packages; overviews are website/routes/extensions,
with guides under website/routes/(content)/extensions and its shared GSX layout.
Core developer utilities remain /tools. Use ExtensionsSidebar for optional package
pages; keep package-specific guides out of core Building Apps. Core transport
primitives such as RequestContext stay in core Reference and may link to an auth
extension adapter example. Source views retain actual moved Markdown/layout/code;
old package/guide/Source URLs are aliases in website/server.goose. Optional package
capabilities have a separate generated category; preserve the no-omitted-category
publication guard. This organization does not supply a plugin loader or installer.
Run tests/extensions_site.mjs and the affected package publication harnesses;
URL changes to auth harnesses require refreshing auth-application/auth-reads
receipts. Core/example runtime sources and immutable evidence remain unchanged.

B183 makes /features a curated capability overview authored in
website/features/catalog.goose, generated by tools/capabilities.goose into
listing.gsx. Use categories, ordinary bullet lists and short supported-scope
descriptions with useful guide/example links; do not turn this page back into
backlog records. Technical completed-work cards and async evidence remain under
/roadmap/implemented. Preserve the separate listing source/output hashes and
Source view of the actual catalog. Run focused feature publication checks for
changes; the legacy manifest features count still describes work records, while
listingCount describes the curated overview.

B180–B182 attach extensions/db/async to the externally owned reactor loop before
initialization. Never nest uv_run from external service; CLI helpers retain their
private loop. extensions/db/reactor maps request IDs/tags to bounded typed tasks;
cancelled delivery does not roll back writes, and native storage drains before
close_ready succeeds. The /database-reads example uses public memory-only rows,
no-store completed SSR/resumption, generated RPC and native-only DTO encoders.
The --native-host build flag selects Goose start/cancel adapters in the server
async-view/action profile; provisional extern adapters retain one i64 argument
but may return existing bounded text/flat-record/bool values. Generated native
values modules must not enter browser builds. Preserve strict owned decoding,
request/generation authority and copied completion events. See database-reactor.md
and async-compiler.md. Build-reactor supplies SQLite's selected dependency
environment; source .build files must not contain machine-specific paths.
Run extensions/db/check_reactor.py, tests/native_results.py and the focused
tests/database_reads_browser.mjs publication harness. The database-reads canonical
v2 profile adds a seventeenth selected source plan; B025 remains partial for
persistence, pools, transactions, migrations and general ORM work. Broad hardening
and the full suite remain deferred under B150.

B184 adds a separate bounded B006 conditional-async initializer in the existing
--async-view profile: signal result = choose ? left(a) : right(b). One static
owner and one conditional async signal, source/constant selector/argument inputs,
and matching defined-async result types are supported. Other combinations reject.
The model uses selector plus selected-argument invalidation; the owner retains
its current pending frame across inactive edits and retires selected work on
branch/input changes. Drain cancellations before reuse and reject stale results.
Do not describe this as a general dynamic graph or implicit branch cache.
Native/Wasm schemas include selected-branch-async-v1. See conditional-async.md,
examples/branch_dependencies and tests/branch_dependencies.py/.mjs plus the focused
browser harness. The eighteenth canonical v2 source profile is branch-dependencies.
Keep Learn/Reference and the actual source-backed player current. B006/B002/B150
broader scope remains pending; do not start an edge-case campaign for this proof.

B185 adds canonical shipping/cart/props source plans, driven through the existing
scripts/build-solid.py and tests/solid_examples.mjs --publication. The harness
checks native/Wasm states, actual served modules, completed resumption, both
browser interaction paths and exact explorer Source. GANDR_EXAMPLES_ORIGIN may
reuse the running preview; otherwise use the configured fixed examples test port.
Write touched reports/screenshots under build/solid-examples-review, preserving
historical results. The selected canonical v2 inventory now has21 profiles; this
expands B001 associations without adding runtime behavior or closing all B001.

Website application structure (B186–B192): `website/app.json` configures the
`filesystem-site` routes/shared inputs; `website/build.py` invokes the page build.
Source headings are relative to website/, while snapshot manifests keep actual
repository paths and code bytes. Teaching examples share Docs at /learn/examples;
Samples remain separate. Compatible Docs navigation keeps the actual sidebar
mounted and resumes page-specific Wasm; this does not expose typed public router
or URL-signal APIs. Extension cards open package-specific introduction/guide
sidebars; planned packages keep their status explicit. Curated Features uses
dense native accordion rows, with technical records under /roadmap/implemented.
Focused checks: npm test -- --site-structure-only (running preview required).

Public copy: backlog/release IDs belong on /roadmap and its detailed records,
not Features, Learn/Reference, teaching badges or extension docs. Prefer ordinary
feature names and descriptive /roadmap links. Keep stable IDs in internal backlog,
verification metadata and historical evidence. Source views retain exact bytes;
edit the actual teaching comment rather than rewriting its display. Check the
published reader copy with python3 tests/public_copy.py.

B194–B196 core increments: default synchronous effects reuse --support and
--support-namespace for ordinary Goose helpers, with one explicit scalar handle
cleanup registration, runtime-only handles, post-DOM apply/cleanup and no SSR
execution. Print-only effects still need no support module; new helper/cleanup
effects reject in async-view/actions and cleanup locals reject in collections
(existing collection helper calls remain). Typed helper signatures are checked
by Goose; no subscribe/unsubscribe language intrinsics were added. Synchronous
conditional memo settle guards use selected dependency masks with conservative
unions/fallback; async dependencies/general dynamic graphs are separate. Default
flat-record signals/drafts now support bounded owned UTF-8 fields and live typed
record props, preserving async-view's distinct internal text classification.
Nested/collection drafts and field-level tracking remain pending. See the new
effect/conditional/string examples, tests/core_examples.mjs and
scripts/build-core-examples.py; npm test -- --core-increments-only runs the five
focused compiler proofs, including fragments and required children. New canonical profiles are effect-cleanup, conditional-
memo, string-store and fragments (25 total selected profiles). No full suite/benchmarks were
run; the old broad compiler reject suite has stale stored-string expectations.

B198 anonymous GSX fragments support both `return <>...</>;` and the parenthesized
form, nesting and wrapper-free sibling output in the normal compiler pipeline.
The experimental collection profile explicitly rejects fragments. The formatter
understands anonymous tags and preserves normalized template text; the real
source-backed example is examples/reactivity/Fragment.gsx with Learn/Reference
coverage and /docs/examples/fragments. Native/Wasm state parity and both browsers
are checked through tests/fragments.mjs and tests/core_examples.mjs.

B197 public copy describes implemented behavior and explicit current limits.
Future-only sketches/package plans/optimization investigations live under
/roadmap; preserved original prose lives in docs/design/website-direction-archive.md.
Do not silently restore them as working APIs. The extension index lists the three
implemented package proofs; UI/search status URLs point to their roadmap plans.

B199 reuses Children for one required ordinary GSX slot. Nested markup supplies
it; an exact `{children}` interpolation places it, including forwarding through
wrappers. Captured environments/component/lexical-instance IDs are compiler-only;
keep receiving runtime ancestry separate from caller name/handler resolution.
Preserve exact-once/drop diagnostics and finite same-wrapper nesting without
allowing recursive component expansion. Output depth remains32; slot handles128.
childrenSlots:1/schema children-slots-v1 pair native/browser modules. Existing
async owners handle eager work and cancellation; there is no new scheduler or
streaming renderer. Collections reject Children, built-in boundary child-shape
restrictions remain, and automatic GSX route layouts/named or optional slots/
render factories are separate. `npm test -- --children-only` proves actual native/
Wasm scope/update/cancellation behavior. The children-slots canonical profile
and tests/core_examples.mjs extend selected publication coverage to26 profiles.

B200 implements matched GSX route layouts in packages/compiler/layouts.goose, through
ordinary Children composition. --layout inputs are outer-to-inner and supported
only by default GSX/Markdown routing, not async/actions/collections. Each file
contains one Layout(children: Children); shared definitions use --include.
Private generated entry names are compiler details. Preserve ordered layout
source hashing, per-leaf native/Wasm schemas, layout state isolation and static
head override order. One-parameter wrappers may surround typed Markdown templates;
metadata-only templates reject GSX leaves. Persistent layout navigation, root
shells, async route configuration and dynamic paths remain separate. Existing
route caches/Source chains include every matching physical ancestor. Run
npm test -- --route-layouts-only, plus routing/
content regressions as needed. Reports belong under build; source examples are
the four actual website/routes/demos/route-layouts files, grouped by Goose catalog
metadata using the existing multi-file Code/Preview viewer, with no new JSON app
configuration. B110 now chooses executable Goose build configuration and a separate
Gandr installer/global CLI, reusing upstream source packages/.build C integration;
none of that new build/plugin/package integration is implemented by B200.

B202 multi-file Source viewer uses one List/Tree picker immediately above the
full-width code area. Do not restore a separate sidebar or duplicate filename
strip. List is the default and retains the Project source files group/button
labels; Tree uses Open <relative path> labels. Shared GSX sourceFile state controls
both modes; CSS supplies layout only. Preserve exact displayed source and
Code/Preview retention. tests/site_structure.mjs verifies geometry, selected
files, narrow screens and mode changes against real samples/teaching entries.


## December15 implementation increments

Current public examples include13 canonical core profiles and34 selected
publication profiles. Focused batch evidence is under build/async-ui-batch;
the complete suite and precision benchmarks were not run for this batch.
Keep existing archived results immutable.

B212/B217 add owned bounded UTF-8 effect triggers and static fn(string)
component callbacks. B213 validates canonical lowercase aria-/data- attributes
and reserves data-gs-*; B216 hidden is a strict boolean retaining state. Native
progress value/max are integer attributes. Existing textarea, keyed string
fields and defined-async string parameters now have explicit source-backed
examples; these proofs do not introduce new ownership/async/collection ABIs.

B225 stores original input positions/files/snapshots on AST nodes for located
unknown-component/prop diagnostics and bounded supported-name hints. Preserve
included-source attribution and Unicode-codepoint columns. B227 Markdown
metadata accepts required string/bool/i64 fields and typed substitutions; null,
optional/default fields, dates, arrays and nested YAML remain unsupported.

B231 onKeyDown exposes event.key only on supported synchronous text controls
through the existing bounded UTF-8 event_text channel. Preserve native defaults;
reject currentTarget.key, modifier/code members and keyed/collection keyboard
handlers. The December18 increment below adds static async-view support. Native tests use the existing generic stage/commit API;
do not add event-zero helper APIs for a single fixture.

The optional UI package now has eight primitives: Button, IconButton, Accordion,
ToggleButton, Switch, Progress, TextField and Checkbox. Actual sources/styles
and native/two-browser proofs belong under extensions/ui. Optional search has a
Goose-owned public-doc exporter, SEARCH2 token postings and a borrowed-byte
native/Wasm query library; no website search field is implemented.

B223 local Linux tool bundle is built by scripts/package-tool-dist.py; refresh
tools before copying and preserve notices/provenance. Consumers require the
system C/pkg-config/libuv prerequisites, without Python/Node. B226 dev replaces
an existing app.css while retaining DOM/signal/Wasm state; no GSX/Wasm HMR.
The dev launcher must exec its server, and normal mode excludes dev scripts/
endpoints. B230 check honors build.goose's selected entry with actual GSX/Goose
checks and process-unique native temporary directories; do not hardcode App.gsx
or share /tmp/gandr-check between checks.

B210's request/renderer animation is GSX-owned educational state. Generic JS
only supplies timing and frame sizing. Its slot/patch scene is explicitly a
streaming-design illustration, not completed B020 integration. Solid2 also
supports eager concurrent work; never imply unique parallelism or a universal
waterfall advantage. B215 removes a pure-intermediate async scheduling barrier
with native/Wasm start-order proof, not a latency measurement.

B229 found a real B099 integration gap: default GSX cannot render values from
ordinary generated Goose library functions. The i18n package works as ordinary
Goose on native/Wasm, but no GSX locale-picker preview or helper/import ABI is
implemented. See docs/design/i18n-gsx-integration.md for open alternatives; do
not invent a duplicate translation runtime or expose an unagreed import syntax.

December15 async expansion: ordinary --async-view supports eight total async
signals, with actual Chromium/Firefox updates/resumption and bounded memory.
The attempted sixteen-signal client exhausted the activation stack; never infer
memory safety/capacity from Wasm file size. Local defined async functions accept
owned shared flat-record arguments; server/RPC and synchronous-helper record
parameters still reject. See async-capacity.md and async-record-arguments.md.

--async-view --stream-output now emits actual typed initial-output producers over
the canonical output package. Each Stream owns its own task coordinator and
runtime: never replace request state with a mutable singleton to reduce copies.
Value slots can stream readiness-checked construction fields; final handoff uses
only the valid completed published image. The native adapter is under
examples/streaming, with real chunked transport begin/write/end/drain and
streaming.js supplying placement only. r_stream_write permits one copied16KiB
write per connection, under the existing global output budget. Disconnects
retire native work; pending sockets/continuations are never copied into Wasm.

This profile is read-only initial rendering: six intrinsic tags without attrs,
i64/bool displayed values,128-byte literal text nodes and32 output regions.
Dynamic children, streaming Loading/Errored/Reveal, rich displayed values,
partial activation, render-policy configuration and production late-error UI
remain pending. The standalone producer conformance uses1024 pages for returned
frame temporaries; the actual page client remains256. Build via
scripts/build-streaming-http.py; verify output with build-stream-output.py
--verify, tests/streaming_http.mjs and tests/stream_transport.py --sanitize.
Normal builds remain Node-optional. Source metadata is captured during GSX
lowering, never reconstructed by parsing generated HTML.


December15 B237–B239: async.goose emits fixed Program/Frame layouts sized from conservative recursive call-site multiplicity and maximum value slots, bounded16/64. Canonical async_frames operations are generic over those layouts; retain legacy concrete runtime types for standalone compatibility. Generated owners/actions/RPC hosts use the generated task Program. No nested resizable frame storage is supported. See async-frame-layout.md and tests/async_frame_layout.py; actualeight-signal browser refresh/resumption passes. The cap remains8, not16.

Nested unkeyed boolean Show now supports parent-gated lifetimes in reserved slots. Selectors use always-live inputs; nested keyed branches/ancestors, branch-local selectors and arbitrary dynamic allocation reject. Ancestor replacement covers descendant DOM work in that publication pass; preserve generation updates while skipping duplicate child placement/removal. tests/nested_children.py, conditional_children_cli.py and nested_children_browser.mjs --fixture cover native/Wasm and bothbrowsers. Mainpreview /nested-children uses nested_children_server generated by build-nested-children.py.

--stream-output now supports static Loading around a component and direct static Reveal orders natural/sequential/together. Default fallbacks stay visible; collapsed and nested streaming Loading/Reveal scopes reject, as do Show/Errored in this profile. Loading uses compiler-known readiness masks; Reveal uses first output readiness, not producer EOF. Match fallback-range templates to current streaming.js, which removes fallback once then appends chunks. Keep source dispatch, visibility gating, producer EOF and descendant lifetime separate. Real /demos/loading-streaming uses unique loading_stream_support to avoid namespace collisions with the original stream model. Build via build-stream-loading-http.py and build-stream-reveal.py; --verify executes optional Node Wasm proofs. tests/stream_loading_http.mjs, stream_loading_dependencies.py, streaming_fallback.mjs and originalstreaming_http.mjs are focused checks. No dynamic streaming, partial activation, inherited render-policy configuration or production late-error recovery is supplied.

Fresh test reports must go under build/. Legacy async_signals.mjs default was corrected after an accidental historical report overwrite; do not run other legacy runners before auditing literal report paths and setting GANDR_TEST_RESULTS_DIR=build. The incident and exact baseline hash are recorded in build/async-core-batch/report-path-recovery.json; no original bytes have been found, and unrelated older reports must not be substituted.

December16 bounded language/workflow increments: default GSX imports now also
accept checked ordinary Goose helper/fieldless-enum packages. Supported helper
parameters/results and transitive imports remain deliberately restricted; see
application-modules.md. Generated-message i18n uses that actual package bridge,
not a duplicate JavaScript translation engine. Compiler manifests carry package
roots and raw dependency hashes; native consumer roots declare those packages.

Default synchronous components accept fn() owner callbacks, bounded nested value
records and whole nested-member draft replacement. Nested draft paths still
reject. Bounded flat-record lists accept checked indexed draft field edits;
invalid indexes trap before pending publication. Per-list validation checks all
keyed groups sharing the source and also works without a For. Keyed row checkbox
changes retain local state on reorder and reject retired generations. These are
not runtime-sized experimental collection store/field-tracking completion.

Static async-view additionally supports checkbox changes and static controlled
select/radio string values. Defined async functions already accept bounded string
parameters; external capability adapters remain i64-based. Reuse the existing
checked/text event ABI. Static text/value generation metadata is emitted through
static_event_generation(): zero for a single owner, one for multi-instance
owners; branch/error generations retain their existing rules. Do not weaken
client generation validation to compensate for incorrectly generated markup.

Experimental GANDR_DEV_STATE=1 supports explicit successful rebuild/restart with
compatible single-root synchronous i64/bool source transfer into fresh Wasm.
Derived values recompute. It is not automatic watching, arbitrary HMR or native
open-resource transfer. Normal builds exclude dev scripts/exports/endpoints.
The browser bridge captures its mounted view root for cleanup and scopes actual
DOM queries to that root, while lightweight test document adapters still work.

Route Source metadata includes contained authored/imported dependencies and
selected generated package sources. Validate raw bytes/hashes and deduplicate
normalized paths against the primary page/layout/CSS prefix. Website publication
must hold authoring/backlog/features inputs steady throughout the build. Nested
error runtime receipts can be generated with --runtime-only after all canonical
required runtime tests; full docs/Source publication checks run again after the
strict site rebuild. Neither phase relaxes source-plan or artifact hash guards.
Fresh December16 evidence is under build/away-dec16; historical results remain
immutable. New explorer examples run actual native/Wasm proofs during site build;
additional per-example canonical v2 receipt associations remain separate work.

December16 afternoon increments: ordinary imported Goose helpers may return flat
i64/bool records through generated one-call, nominally typed boundary copies;
foreign bools normalize to local0/1 storage. Strings/nesting/record parameters and
native/transitive helpers remain restricted. Imported scanner errors now carry
original helper token locations, stable GANDR-M codes and supported hints.
Default synchronous owner callbacks accept flat records/imported enums, and
flat-record effect triggers compare semantic fields.

External consumer filesystem sites now use executable build.goose, support
matched synchronous GSX/typed-Markdown layouts and export a fresh plain-host tree
under build/gandr/static. Source/layout snapshots and checked per-page Wasm cache
keys must include live dependencies, package membership, tool/stdlib contents and
pre/post compiler guards. GSX checks/native relinking remain conservative. The
canonical sample is examples/apps/filesystem-site (13files,7routes); display and
download use those actual files. Dynamic/RPC/streaming and route CSS composition
remain unsupported by this consumer profile.

Native consumer hosts opt supported plain buttons into bounded replay while Wasm
loads AFTER host JavaScript begins. Forms/text/links/keyed/generation targets and
events before host-script load remain excluded. Preserve normal commits between
replayed events and failure/exit cleanup. HTML escaping now copies unchanged
spans in bulk without merging distinct context/control entity rules. No SIMD or
measured speedup is claimed. Final publication uses strict example receipts; an
explicit contributor --bootstrap-examples build suppresses receipt claims only
while preparing a fresh runtime preview. Never present bootstrap metadata as
final verified publication. Fresh batch evidence: build/three-hour-dec16.


B292 adds a Goose-owned automatic rebuild coordinator only for existing GANDR_DEV_STATE=1 single-root scalar dev sessions. It watches entry/src and live known-import bytes, builds separately while the old backend serves, keeps the old backend on failure, and restarts after success for the existing typed browser transfer. CSS stays independent. Reusable bounded C process-group helpers provide OS mechanics; cleanup retires owned children. Ordinary dev remains one-shot; rich/keyed/async/effect state and backend resources are not migrated. Canonical teaching sources: examples/development-reload; actual browser proof: tests/dev_coordinator_browser.mjs. Installed launcher uses the bundled coordinator with no consumer Python/Node. No general HMR or native stack migration is claimed.


B293 extends ordinary imported Goose helpers to supported flat i64/bool record arguments, including record/scalar/text/enum result adapters with exact nominal identity and owned foreign construction. Public sample examples/modules/record-args uses unique package summaries; native/Wasm call-count instrumentation lives only in build. No string/nested foreign record fields, structural coercion or native capability widening. B294 extends explicit effect cleanup to multiple paired scalar helper locals/registrations, program-specific global compiler registry spans and reverse teardown before changed apply/disposal. Equal staged writes retain resources. Canonical EffectCleanup includes Keep count; tests/core_examples.mjs checks actual client lifecycle and browser DOM-before-effect ordering. Async cleanup/captures/dynamic effect ownership remain pending. These are bounded increments under still-partial B008/B009/B099, not full Solid2 conformance.


## Standalone documentation — B311

Canonical public articles live in `docs/learn`, `docs/reference` and
`docs/extensions`, mounted through `website/layouts` at stable site URLs.
Keep headings/prose/actual fenced code/output and repository-relative links
readable without the site. Use the optional HTML-comment annotations documented
in `docs/reference/documentation.md` for checked Code/Preview/Output enhancement.
Markdown-owned complete synchronous examples generate artifacts under build/;
reusable/project examples retain their real source files and derived, checked
Markdown fences. After changing their source, run `make docs-sync`; ordinary
builds reject stale source-linked fences without writing. Do not author a
parallel hand-maintained copy or replace readable fences with :::example names.
Keep full samples as real projects. Run tests/standalone_docs.py and focused
documentation/sanitizer/browser checks for extraction/publication changes.
B312 records compiler-owned LSP direction; the current extension still provides
highlighting/formatting only until that queued implementation lands.


## Per-route prerendering and native LSP — B313/B314

Synchronous consumer filesystem sites can select prerender URLs through their
existing Goose build-selection output (`prerender=/url`, or `*`). See
examples/routing/prerender/build.goose and docs/learn/building/rendering.md.
Unselected routes stay SSR; build generates a policy and hash-checked cached
HTML, and export emits selected files plus hosting.json. No-selection export
retains whole-site behavior. Preserve atomic output replacement, policy/renderer
cache inputs, static Wasm activation and request-renderer bypass. Generic public
assets, dynamic parameter enumeration and deployment adapters stay B100.
Run tests/route_prerender.py and tests/route_prerender_browser.mjs sequentially
on reserved5588/5589; installed proof is tests/ssg_lsp_installed.py.

The compiler owns stdio LSP through gsxc --lsp / gandr lsp. Its first profile
uses full-document versions, UTF-16 positions and unsaved local GSX import
buffers, sharing the real parser/module loader/lowerer. Existing fatal analysis
runs in a bounded native worker; C supplies only framing/process mechanics.
Never execute build.goose, fetch packages or emit/build application outputs for
editor checks. Thin VS Code transport/diagnostic display lives in lsp.cjs;
keep workspace trust, stale-version guards and normal formatting. Ordinary
Goose LSP stays upstream. Async/project context, completion/navigation/rename
and multiple-error recovery remain partial B312. Tests: tests/lsp.py plus the
editor npm checks; package all3 runtime .cjs files in the VSIX. Native POSIX
worker code must be excluded/adapted for the deferred browser compiler.


## Versioned roadmap — December17

The release sequence is0.1 Initial git (snapshot of existing working/partial
prototype),0.2 Core Language (language/compiler/LSP/runtime/framework/tooling),
0.3 Batteries Included / Extensions,0.4 Benchmarks and Optimization, then1.0
Stabilizing. Later/research remains unversioned and preserves explicit
post-launch deferrals. Initial source publication does not require completing
all partial umbrella features. B315 owns the narrow source-readiness review;
no Git operation is authorized by this roadmap change. The persistent ToDo
backend remains1.0 under the prior explicit deferral. Keep phase/category/item
mapping in website/roadmap/roadmap_catalog.goose and status in burndown.md.
Detailed R01–R24 criteria are broader integration/stabilization criteria, not
0.1 gates. Do not automatically pick up0.2 feature work before the agreed initial
publication readiness task when asked for the next priority.

0.1 also retains small near-complete close-outs (initially B088/B091/B107); do
not automatically defer every partial feature. Review actual remaining scope,
finish small supported slices and mark complete only with evidence. Broader new
functionality stays in its later milestone. Proposals is a separate unversioned
section below1.0; B261 async-parameter specialization/body rewriting belongs
there and remains a design proposal. Preserve explicit post-launch reviews in
Later/research. None of this authorizes a Git operation or implementing all
proposals. Next candidate after roadmap publication is B088 close-out review.

Final December17 refinement:0.2 Core Language covers compiler/LSP/reactivity and
async semantics; new0.3 Framework and Developer Workflow owns routing,
rendering/SSG, HTTP/deployment, build/install/reload and documentation tools.
Batteries Included / Extensions is0.4 and Benchmarks and Optimization is0.5.
0.1 close-outs,1.0 stabilization, Proposals and Later/research are unchanged.
This supersedes the preceding combined0.2 grouping.


## Initial source snapshot close-outs — December17

The remaining0.1 work is B088/B091 documentation close-out, B107 private editor
distribution, B315 source readiness and B316 final first-party source formatting.
Run upstream Goose formatting for authored `.goose` and Gandr formatting for
authored `.gsx` after functional edits settle, then synchronize displayed source
fences and verify the build. Exclude vendored/generated/historical bytes and
intentionally invalid test fixtures, documenting explicit exclusions. Never
rewrite immutable `results/` evidence. No Git action is authorized.

The public roadmap and detailed burndown list pending work only. Completed and
cancelled work records stay in docs/design/burndown.md, not public archive routes
or raw backlog endpoints. Curated Features summarizes material working platform
and extension capabilities; completed docs/design/visual chores simply leave the
pending list. Keep `.gsx`: extension naming is discussion only, no rename.

## December18 core and build increments

The user's latest release decision supersedes the earlier0.1 initial-Git groups:
first Git publication is unversioned readiness,0.1 is Core Language,0.2 Framework
and Developer Workflow,0.3 Extensions,0.4 Benchmarks and Optimization, then1.0
stabilization. See docs/design/release-plan.md. No Git action is authorized.

B333 development filesystem sites now use checked synchronous ABI2 page libraries
and a stable native host; B328 uses one sequential resident GSX process with a
bounded parsed first-include snapshot and private fork/CoW compilation. Validate
source generation and executable identity; ordinary Goose-prefix/unsupported
profiles remain uncached. These are not generic async module support or parallel
AST mutation. Live5575 uses build/b328/website and frozen build/b328/sdk with a
source producer +ordinary native watch. Do not overwrite that running SDK.
Publication metadata may lag automatic host replacement: inspect actual process
ownership before stopping anything. New SDKs belong in distinct build paths.

B335–B341 retain fresh compiler/website performance follow-ups in0.4. Shared
catalog/snippet changes still broadly invalidate website page libraries; do not
claim that every new teaching example builds in the one-page hot-edit time.
B334 optimization flag qualification stays separate from functional changes.

B004 accepts fixed nonzero-arity async signal initializers without dummy source
dependencies. Defined synchronous helpers return bounded owned UTF-8 text and
allow ordered pure local let bindings, if/else and typed returns. Emit actual native
locals, not repeated expression substitutions. A synchronous helper waits for
all its arguments before invocation; B261 parameter-read suspension/body rewriting
is not implemented. External synchronous capabilities remain scalar, synchronous
record results, loops, mutation, effects and suspension remain unsupported. Sources/qualification:
examples/async_helpers, tests/async_helpers_cli.py, scripts/build-async-helpers.py.

B012 allows no-argument focus/blur and typed onKeyDown/event.key in static async
components. Keep key text owned/bounded and preserve browser defaults. Text/key
handlers sharing a control emit one component generation identity. Existing
text-event ABI/owner scheduling are reused, not another JavaScript app model.
The single-owner B002 flush path now retains unrelated pending work and local
reversions using conservative async-input masks; dependent changes still cancel
stale work. See examples/async_focus, examples/async_keyboard and focused tests.
These do not complete general forms, dynamic owners or all Solid2 scheduling.

The native LSP additionally supplies current-document component outlines and
standard document formatting over unsaved buffers with UTF-16 whole-document
ranges. Formatting invokes the installed gsxfmt peer through the bounded native
worker; no shell, file writes or application builds. Keep the existing single
VS Code CLI formatter provider. VSIX0.0.9 includes the thin outline provider,
not a new editor-side semantic parser. Broader LSP profile context remains pending.

B342 tool bundles ship the complete packages/runtime closure and matched task/
clock bridges. Relocated native/Wasm proofs run outside the checkout with no
consumer Python/Node in PATH; Node/Python remain contributor test tools. Fresh
SDK evidence is under build/core-dec18. Direct async profile qualification does
not establish automatic async app scaffolding. New teaching demos start from a
completed native snapshot at build time; don't call them per-request async SSR.
Their source-backed examples have focused native/Wasm/browser proofs but no
new canonical v2 catalog receipt; leave publication labels honest.

The subsequent December18 B012 increment also allows component forms and
no-argument onSubmit handlers in the static async-view profile. Native required
validation applies to supported controls; valid submit prevents navigation and
uses ordinary scoped event dispatch. Keep edited/submitted sources distinct
when only submit should fetch. Do not set synchronous form_controls serialization
flags for an async form. Files, serialization, domain/server validation, reset
synchronization and mutations remain separate. Native/Wasm/two-browser plus
relocated SDK evidence: examples/async_submit, build/async-submit.

B084 December18 async call/argument/expression/return errors now use actual AST
positions against the originating function's source snapshot. Shared expression
parsing records literal/compound/member/index/conditional positions before they
are used; no synthetic spans are fabricated. CLI columns/excerpts are one-based
Unicode codepoints; LSP keeps UTF-16. Preserve existing default-profile source
attribution and honest fallback locations for graph/missing-path checks. Exact
checks and source-backed invalid/correct files: tests/async_diagnostic_locations.py,
examples/tooling/async-diagnostics. The code-only live viewer and current SDK
installer are qualified; async editor project context remains separate B312.

Async type/arity diagnostics also name the called function, public argument
number, expected/actual authored types and expected/received counts. Return
mismatches name their function/types. Preserve existing message prefixes, null
codes where no stable repair code applies, structured locations and authored
record names. Do not borrow text-arena views across type-label allocation.
Nine checkout/installed CLI cases cover this addition.

## December18 development detection update

The normal Goose coordinator now uses pinned goose-watch Linux notifications
with explicit directory discovery,25ms quiet settling and one build at a time.
Edits during compilation are queued; source consistency is checked before
publication. Two-second safety scans and250ms polling fallback remain.
The contributor website producer shares the native capability over an owned
helper pipe; installed user watches need no extra watcher process/Python/Node.
Vendor capacity adaptation and provenance live beside goose_watch and in
third_party/dependencies.json. B301 is partial for broader platforms/hardening;
B302 process migration remains deferred. Focused checks: event_notifications.py
and installed native_watch.mjs (notification routed +polling minimal profiles).
Do not overwrite the frozen build/b328/sdk while promoting newer SDKs.

December29 filesystem-site development update: `gandr dev --watch` discovers
inputs without compiling all routes. The dev client's automatic route requests
select GSX/Wasm/native builds after invalidation; unrequested changed routes
wait. Preserve matching HTML/state/Wasm publication, last-good/error feedback,
per-route revisions and complete normal build/check/export behavior. Partial
development snapshots are format3 (complete format2/C ABI2 remain supported).
Use `npm test -- --on-demand-dev-only` for this path; old eager site-wide-revision
test assumptions do not apply. See docs/design/native-route-modules.md.

December30 website producer watch exports reuse only source/copy bytes already
verified in that process, with unchanged device/inode/size/mtime/ctime at both
paths and a matching prior publication hash. Changed inputs/copies still take
full byte validation, with final identity fences and success-only cache updates.
Normal exports and producer restarts validate ordinary source files afresh.
See tests/website_source_project.py and docs/design/website-watch.md; this does
not relax the native builder's exact dependency/output validation.

Website watch uses pinned doit0.37.0 for documentation, examples, capability data,
Source navbar and watch-only sitemap/declared-include dependencies.
`tools/examples.goose` emits per-symbol module requirements; handwritten providers
are declared in `website/buildtools/page_dependencies.py`. Markdown example
directives declare their dependencies. Do not restore a separate website GSX
parser/include-discovery tool; the general compiler validates actual GSX.
Run `make setup-website` once, then `make dev` selects `.tools/website-python`.
Setup is hash-verified wheel installation only: no hooks/source builds/bytecode
compilation. Native application/SDK builds do not depend on Python/doit. Keep
registered inputs, missing-target regeneration and the during-task identity
fence; task success is not a documentation verification receipt. Focused check:
`.tools/website-python/bin/python tests/website_generation_tasks.py`.
Preparation declarations use existing manifests/receipts, not a Python Goose
parser. Watch example generation stays bootstrap/source display, without running
verification plans. Normal exports validate all declared module/input hashes; changed
watch candidates execute the same validators. Additional focused
checks: `tests/website_generation_preparation.py` and
`tests/website_source_project.py` with the same interpreter.

Direct page-edit optimization: request-directory notifications wake demand
processing without marking sources dirty. Reuse exact file digests only within
one observation, resetting before the next. Edits confined to existing page
sources in the current route plan skip host preparation; route membership,
shared/config/native and unknown changes retain full preparation. Requested
builds still validate exact inputs and publication; do not absorb late edits
into the accepted key after a job. See docs/roadmap/B335.md for measured scope.

Native CLI/site-build hashes use packages/cli/build_hash and pinned goose-hash,
with runtime CPU dispatch and portable Goose fallback. Preserve exact lowercase
SHA-256 identities and initial/final content checks; this is not a stat-only
cache or a browser/application hash migration. Route emission reuses observed
dependency bytes across stale unopened manifests, but compares each expected
hash and fresh-verifies distinct files before publication. Focused checks:
`npm test -- --build-hash-only` and `npm test -- --on-demand-dev-only`.

Development native modules may reuse the pinned Goose `--emit-runtime` object
for eligible package-free pages. Runtime symbols must remain hidden and live
state private per image; keep ABI2 shutdown order and checked/debug behavior.
Verify runtime source/object/cache bytes and candidate modules before publication.
Packages, refs and customized toolchains retain the full Goose shared driver.
See docs/design/native-route-modules.md; extend the existing on-demand proof
instead of adding a broad test campaign for each cache refinement.

Coordinator waits must honor the remaining25ms quiet deadline. Defer queued
demand while source changes are pending, including between queued jobs, and
discard old generations after observation. Child completion polling is10ms only
during builds; preserve idle notification behavior and2s safety scans. Measure
browser request arrival separately from dispatch; the browser still polls250ms.

## Upstream issue and workaround tracking

Maintain docs/design/upstream-followups.md whenever a dependency defect is
reproduced or local code compensates for a limitation. Record the precise owner
(native Goose, Goose-to-Wasm or community package), pinned version/platform,
minimal reproducer, evidence, local patch/workaround, proposed upstream fix and
removal criteria. Distinguish intentional limits and unconfirmed hypotheses from
bugs. Preserve licenses, patch provenance and dependency hashes; do not call an
experimental probe a shipped fix. External issues/PRs require authorization.
B344 records a later pinned-source/patch-series toolchain option; current binary
installation remains unchanged, and contributor build dependencies must not
silently become requirements for Gandr application developers.

Website preview selection (December 29): retain roughly half of the small
teaching previews, choosing interaction where it explains timing, focus, keyed
identity or lifecycle behavior. Source alone is enough for straightforward
syntax, value passing and near-duplicate variants. For new teaching examples,
decide whether a preview materially clarifies the concept; do not automatically
add a public demo route. The catalog preview URL is the selection authority.
Keep source-only documentation players valid for single- and multi-file examples.
The landing counter remains interactive; the async teaching animation runs
inside its Learn lesson. Complete samples and separately prepared runtime/HTTP
applications retain their existing contracts.

December30 website dirty-graph update: pass changed paths through existing doit
input/output declarations. Propagate only changed output bytes; retain unrelated
nodes. Route discovery uses membership, and include selection uses explicit
Markdown-reference projections. Watch export processes dirty/new copies using
previously verified records, with touched-file mutation fences and periodic
copy-integrity checks; startup/non-watch exports validate all inputs. The current
native compiler's exact dependency/output checks remain unchanged. Extend the
two existing focused website preparation/source-project checks for this path.

Example display watch nodes come from `build/site-examples/tasks.json`, emitted
by the Goose generator's actual file reads. Consume these declarations and the
native bootstrap receipt; do not maintain a second example/compiler source list
in Python. Batch dirty component names into one trusted bootstrap invocation;
full/verified generation remains complete. Internal `.nodes` fragments and task
declarations are contributor build products. `tests/example_display_nodes.py`
checks one real source edit, unrelated module bytes/mtimes, repair and restore.

Source-view example snapshots are runtime data: `sources.json` plus its SHA-256
`revision.txt` under build/site-examples/source-map. Keep the authored reader in
website/host/source_index/example_sources.goose stable; do not embed source text
back into generated host code. Preserve candidate validation, request snapshot
pinning, last-good behavior and both resources in checked export/bundle inputs.
Focused reader/data/bundle proof: tests/source_index_data.py. This does not
prerender pages or alter the browser-demand compilation contract.

## Optional Slipstream local tooling

The repository vendors a verified, contributor-only Slipstream archive under
`tools/slipstream/vendor/`. It is a relative `file:` dev dependency, not a
runtime requirement for Gandr applications. Install it data-only with
`npm install --ignore-scripts`; package hooks and binaries are never run by the
install transaction. See [local setup](tools/slipstream/README.md) for the
archive pin and project lifecycle. The coordinator starts the package-owned
engine and controller with `npm run slipstream -- up` and stops them with
`npm run slipstream -- down`. Slipstream uses loopback port 5392, separate from
Gandr's 5575–5599 application ports. Use the installed
`node_modules/slipstream/docs/local-engine.md` for the local lifecycle.
Use the project-local package for this workflow. It does not authorize a
global install, a remote Wrangler command or cloud deployment.

## Slipstream Local Workspaces

Read `node_modules/slipstream/skills/slipstream/SKILL.md` before using Slipstream.
The coordinator runs `slipstream up` from this project root; assigned workers use
its real workspace handoff. Configuration is in `slipstream.json`; private state
is in `.slipstream/`. Never fabricate bindings or replay unknown commands.
