# Goose full stack project notes

Start with the root [README.md](../../README.md) for the current high-level language overview, motivations, influences and implementation status. These notes retain historical experiments and decisions that may have been superseded.

See [design-and-plan.md](design-and-plan.md) for the consolidated discussion, including Solid 2.0 async semantics, component syntax choices, src/compiler/build details, Wasm size and linking, strings, resumption, and proposed next steps.

## Main motivating goal

Clarified by Toby December 8, 2026:

The goal is a full-stack language and framework that:

1. Builds faster than Rust.
2. Runs faster than SolidJS, Svelte and Vue.
3. Is easier for LLMs to write than Rust, avoiding repeated builds to resolve lifetime issues.
4. Is memory safe without a large runtime or garbage collector.

These are targets to validate, not achieved guarantees. SolidJS supplies inspiration and guidance for reactive behavior and high-level APIs; Leptos supplies inspiration and guidance for Wasm engineering. These influences serve the goals rather than define the project's motivation.

The governing design reference is now explicit: full Solid 2.0 functionality and general high-level API design, with Leptos informing Wasm-specific choices. GSX/JSX is the initial component format; Svelte-like templates may be evaluated later. See [solid-compatibility.md](solid-compatibility.md) for the coverage ledger and scheduling differences, and the [Solid-to-GSX example catalog](../../examples/reactivity/examples/README.md) for runnable translations. Current examples are incremental conformance targets, not a reduction of the intended product scope.

Toby's primary motivation, recorded December 6, 2026, is to make Goose a strong language for LLMs to author complete full-stack websites. The desired result combines simple, concise application code, fast development feedback, native backend binaries, and small reactive Wasm clients.

The appeal is the combination of systems performance and a memory model an agent can use directly. Compiler-managed data stacks and flat inline values offer many arena-like allocation and reclamation benefits without handwritten lifetime annotations, per-object allocation, or garbage collection. Toby expects this to reduce the compiler repair cycles an agent can encounter in Rust, while producing smaller, more efficient deployments than typical Go applications. These are motivating hypotheses, not established results for complete web applications.

The framework should let an agent express UI state, derived values, async data, server operations, and event handlers with few concepts and little boilerplate. Fine-grained reactivity, streaming, resumability, and lazy loading are proposed ways to deliver that experience efficiently. Implementation choices should support this central goal.

## Concurrency and Wasm priorities

Toby reaffirmed Solid 2.0 as the async behavioral reference after the Svelte 5 comparison. Template syntax remains undecided. The intended direction is async values composing through reactive derivations with coordinated pending/error/refresh behavior, rather than treating the current explicit two-source resource as the final API. Exact feature scope, scheduling rules and surface syntax still need design.

Toby subsequently clarified that the customer examples must remain tests of general machinery, not drive a one-off graph implementation. The goal is a general async runtime and reactive scheduler supporting eventual Solid-style DSL authoring. Compiler-generated wiring should hide node IDs, masks, continuation routing and graph construction. Prioritize a reusable runtime/compiler contract and varied conformance cases over further customer-specific graph features.

Toby clarified that Promise.all-style concurrent loading must be available in both server and client code. Application authors should be able to start independent operations together and join their typed results without manually managing worker threads, queues, or result routing. This requires a usable concurrency API; it does not require whole-program automatic loader scheduling in the first version. Concurrency means overlapping operations, not necessarily executing them on different CPU threads.

The implementation can start with a straightforward backend: worker dispatch on the native server if suitable, and browser asynchronous I/O through a thin host bridge for Wasm. The application-facing behavior should be consistent across targets. Failure, cancellation, and ownership rules still need a concrete design.

Caching parameterized requests is a desired future feature. Toby explicitly deferred detailed cache design while validating Wasm; no caching or deduplication is needed for this prototype.

The current code-splitting direction is one Wasm application module per page/route, with multiple components sharing that module. Independent island modules and shared Wasm libraries are deferred for a later feasibility review; the current compiler lacks the coordinated linking/memory support we would need. Wasm itself does not rule them out. Measured library costs mean the original tiny-island assumption is not established. See the consolidated design for the gweb HTTP/event-loop comparison and current splitting decision.

Wasm viability is the first technical gate. Toby does not consider translating Goose application logic into JavaScript a satisfactory target for this project; that direction would overlap too much with gweb. A thin JavaScript bridge for browser APIs is compatible with the goal. The existing run of third-party prebuilt Wasm benchmarks establishes execution only, not a working Goose UI toolchain.

The first proposed prototype should compile Goose source locally to browser Wasm, retain state across event calls, update the DOM through the bridge, and overlap two asynchronous reads before joining their results. Check variable-size data ownership and capacity failures, repeated operation cleanup, stale completions, build turnaround, and total Wasm plus JS size. Then demonstrate the same concurrency contract in a native server. TSX-style component syntax, resumable serialization, island splitting, and a custom scheduler can follow this gate.

## Wasm prototype result

The [implemented prototype](../../examples/interop/README.md) uses goose-to-wasm v2026.5-2 for the browser and upstream Goose v2026.5 with goose-net v1.8.8 for the native server and native client. Application logic is Goose; a JavaScript host exposes browser capabilities. No custom reactive system or component syntax was added.

Thirty checks passed in Node, Chromium 149, and Firefox 146. In the initial recorded run, the two delayed sources (300 ms and 500 ms) joined in 505–506 ms in browsers and 501 ms natively. State persists across events, larger responses remain available after callbacks, stale/duplicate completions are ignored, failure and cancellation paths work, and tested repeated operations reuse warmed linear memory. [Test evidence](../../results/prototype-checks.json) records exact versions, timing, and file sizes.

The major constraint established so far is the compiler's checked fixed-region memory strategy: one data region can exhaust before the configured 16 MiB overall maximum. Oversized growth and invalid indexing fail explicitly in the exercised cases. The full diagnostic application is approximately 127 KB of Wasm before compression, so compact-island claims remain unproven. The concurrency mechanism is an explicit start/join state machine, not a finished Promise.all-style authoring API.

## Binary resumption result

The [binary resumption test](../../results/resumption.md) now establishes one JS-to-Wasm bulk copy of a native Goose state image into final typed client storage for a versioned fixed integer/array schema. Chromium and Firefox preserve all initial counter/list DOM nodes, pre-load input, and focus; there is no JSON parsing, initial DOM rendering, or client data initialization during activation. Browser mutations round-trip back to native Goose. All 50 concurrency and resumption checks pass. The image is 1,304 bytes and the separate resumption module is 19,723 bytes raw. This is a bounded-schema proof, not general native/Wasm layout compatibility or evidence for variable-length reference graphs.

## Native reactor implementation

The [native server specification](server-architecture.md) now defines a libuv reactor with Goose request frames and completion dispatch. A separate [implementation](../../website/host/reactor.goose) exercises nonblocking inbound/outbound HTTP sockets, concurrent joins, deadlines, cancellation, bounded resource admission, and isolation of simulated blocking drivers. The target is many waiting requests per loop thread, with later multi-loop sharding. The current HTTP transport is deliberately restricted and is not production ready; full parsing/keep-alive, real database adapters, streaming backpressure, and operational validation remain required. The old six-worker demo server is retained independently.

## Implications for design and evaluation

Toby confirmed **[Par](https://github.com/par-team/par-lang)** is the forgotten language. Its [automatic-concurrency video](https://www.youtube.com/watch?v=tpICs7uG3n8) walks through a concurrent downloader, and its [example pipeline](https://gist.github.com/faiface/a6194bf3e7fc9539f11f1fe48d15076f) maps downloads and merges progress streams. Par combines dependency-driven concurrency, linear/session types and a restricted communication structure supporting deadlock freedom. Relevant research directions are compiler-wired async dependencies, structured task ownership and selective protocol checks; adopting Par's entire channel-based foundation is not a decision. Our arenas/task handles do not establish its static guarantees, and reactive signals retain different semantics from one-shot tasks and event streams. See the December 7 response entries for evidence and qualifications.

The older [Warp language notes](../../../../hold/warp/lang/lang.md:17) independently record the same central goals: bare-name signals, compiler-managed inherently async tasks and type safety, illustrated by a reactive Hacker News client. They list Dart/Flutter null-safety syntax, Solid signals, Qwik's on-demand client bundles and Rust enums/traits as inspirations. These are historical reference ideas, not automatic new GSX decisions. A Roc attribution in Warp's exhaustiveness checker also exists in the sibling Borgo source and does not identify the separately remembered second language with confidence. See the December 7 response log for the search result.

B003 is now implemented as a [general typed task runtime](task-api.md), separate from the earlier fixed pair/graph fixtures. Typed owned stores, opaque task handles, joins, deadlines, cancellation, slot reuse and supersession run on native Goose and Wasm. Real native/browser HTTP shares one Goose model; 74 task checks and the full 383-check suite pass. B004 must now generate task frames/continuations from async signal computations, without exposing worker queues or generation management to authors.

On returning to core work, the compiler implemented the [scalar scheduling contract](reactive-scheduling.md): staged writes and committed bare reads, accumulating compound/updater targets, one browser microtask commit, explicit source/host flush, pure event-expression latest previews, DOM-before-effect ordering and disposal guards. The previous immediate intra-event memo reads are deliberately changed. That milestone passed 309 checks; the subsequent typed task API brings the suite to 383. Held async frames, callback flush scopes and native scalar scheduling wakeups remain open rather than being presented as full Solid 2.0 parity.

Toby approved exploring Rx-style time/source/sink composition, then authorized the first implementation. [The owned stream runtime](stream-runtime.md) now supplies interval, debounce, sample/with-latest, combine-latest, bounded zip and latest-only work routing in Goose. It preserves equal event occurrences, bounds queues and validates cancellation/disposal across native and Wasm; Chromium/Firefox exercise actual browser timers. This is ordinary Goose library composition, not GSX stream syntax or a replacement for the Solid 2.0 async graph. B047 tracks remaining operators and integration; B048 records the completed first slice.

Toby requested dogfooding the compiler in Goose before expanding the language. The GSX compiler now lives in [src/compiler/](../../packages/compiler/README.md), entirely in ordinary Goose, and `scripts/gsxc` builds/launches its native executable. The former Python compiler is removed; Python remains only in build/test orchestration. Nine migration cases preserve generated output and schema fingerprints apart from the attribution comment, and all 197 existing checks pass with the Goose implementation. Eight additional CLI checks cover port-specific boundaries. This changes the implementation language without widening the supported GSX subset or changing the Solid 2.0/Leptos design references.

Toby clarified the preference for a `signal` keyword. The canonical GSX examples now declare `signal count = start;` (optionally `signal count: i64 = start;`), read `count`, and write `count = count + 1`, `count += step` or `count++` in event handlers. Props and memos remain read-only. The compiler generates the same change detection and memo/DOM propagation underneath. The prior explicit-setter syntax is transitional compatibility rather than the chosen source style; memo syntax is unchanged for now.

The GSX prototype uses unified bare-read declarations: `signal doubled = count * 2`, `signal count = untrack(start)`, `count = count + 1`, and `{doubled}`. Signals and derivations are source values, not callable getters; tracked dependencies infer read-only derivations while untracked initial seeds create independent writable state. Explicit `createMemo` remains transitional compatibility. `effect(doubled) { value => print(value); }` has tracked-compute/untracked-action behavior after committed DOM updates. Scalar microtask batching is now implemented; cleanup, richer calls and async scheduling remain pending. `Minimal.gsx`, `SignalEffects.gsx` and `Scheduling.gsx` provide native/Wasm conformance cases; dynamic dependency tracking is not yet implemented.

Toby chose Solid-style component functions and JSX as the next prototype format. The [language/transpiler prototype](solid-language-prototype.md) now parses `.gsx`, infers signal/memo dependencies, expands static component instances, and generates ordinary Goose for native SSR and Wasm events. Application authors write signal declarations, memo computations, assignments and markup, not graph masks or event dispatch tables. Live read-only integer props, boolean signals and inline conditional text now support the translated examples. Async lowering, richer values, dynamic scopes and composition remain future work.

The [async graph continuation](async-graph.md) extends the paired-resource experiment with orders → subtotal → async quote → grand total, alongside an independent profile branch and a final coherent boundary. Separate resource scopes support cancellation/disposal isolation in one Wasm instance and one native request. Dependencies remain explicitly declared in Goose; automatic tracking and the final authoring surface have not been implemented. This continues toward the confirmed Solid 2.0 behavior while deferring template syntax.

The next working [reactive async slice](reactive-slice.md) now uses plain Goose for shared typed tasks, customer profile/orders, a derived total, server rendering, and Wasm resumption. Selection changes retain old data until both new results succeed; errors preserve the previous pair; retries, supersession and disposal are exercised. The small library hides generation/slot handling behind a typed paired resource. It is not a general dependency graph, Gandr syntax, or full Solid 2.0 implementation. No component grammar has been chosen.

- Favor a small, consistent API with precise types, clear examples, structured diagnostics, and actionable compiler errors. An unfamiliar language needs documentation an agent can fit in context.
- Measure success on complete application tasks: acceptance checks passed, time to a working result, generation and repair tokens, repair cycles, source size, and ease of reviewing changes.
- Measure cold builds, incremental builds, typechecks, and test turnaround separately. Compiling through C can still make optimized builds expensive; useful development and release modes may differ.
- Measure total browser delivery, including Wasm, JavaScript glue, serialized state, and lazy modules, alongside startup, first interaction, update latency, and memory.
- Compare equivalent behavior against practical alternatives, including generated JavaScript. Include forms, lists, async refresh, navigation, and database-backed operations rather than relying on a counter or compute kernels alone.

Goose has a runtime support layer; the useful claim is no garbage collector or general-purpose heap allocator in the Goose memory model. A web framework still needs memory management, scheduling, I/O support, and a DOM bridge. Compact Wasm and simpler ownership are plausible advantages, but neither guarantees better overall application performance or fewer agent errors.

## Related projects

Research checked December 6, 2026. The projects below overlap in different ways; their published performance claims have not been independently reproduced here.

### gweb

[josephheinz/gweb](https://github.com/josephheinz/gweb) is the closest Goose framework found. Source inspected locally at commit `1ab4cd1`, release v1.8.8. It provides file-based routes, a native server binary, server-rendered templates, and components written in a Goose subset.

Its component compiler implements `@state`, `@computed`, dependency bit masks, ordered derived computations, and targeted DOM updates. Its documented features include async HTTP handlers, shared stores, lifecycle hooks, and typed component props. Browser modules are generated JavaScript; state is serialized as JSON. Its client subset has meaningful restrictions, including at most 31 reactive names per component and one array state declaration.

This is substantial existing overlap with Gandr. Evaluate its component compiler, semantics, and developer experience before starting a new one. Its JavaScript client also offers a useful comparison for a Wasm implementation. Source and documentation were inspected; gweb has not been built or tested in this project.

### Goose Web

[aurthurm/goose-web](https://github.com/aurthurm/goose-web) provides typed routes, JSON validation, SQLite, HTML templates, and streaming in a native executable. Its documented application handlers are synchronous over a nonblocking readiness loop. It is a possible server foundation rather than evidence of the complete proposed reactive Wasm architecture.

### Tern

[Tern](https://ternlang.dev/agents/) explicitly targets coding agents with familiar syntax, actionable diagnostics, a compact language reference, and fast feedback. Its language site advertises native and Wasm targets and the Roost server framework. This is a close match to the agent-authoring motivation; the reviewed material does not establish an equivalent resumable reactive browser framework. Treat its benchmark numbers as project-reported.

### MoonBit and Luna Sol

[MoonBit](https://docs.moonbitlang.com/en/stable/language/index.html) explicitly positions its toolchain for AI-assisted development and supports native, Wasm, WasmGC, and JavaScript targets. [Luna and Sol](https://github.com/mizchi/luna.mbt) provide reactive UI, SSR, streaming helpers, and islands. The main browser examples target JavaScript; the repository separately describes a WasmGC island proof of concept.

The memory model differs: [MoonBit's FFI documentation](https://docs.moonbitlang.com/en/stable/language/ffi.html) describes reference counting for C and Wasm and host GC for JavaScript and WasmGC. It shares the simpler-language and compact-delivery goals without Goose's data-stack model.

### Leptos

[Leptos](https://github.com/leptos-rs/leptos) already combines Rust, browser Wasm, fine-grained reactivity, server functions, and streamed server rendering. It is a useful behavioral comparison. The proposed Goose approach would need to demonstrate an advantage in agent authoring and iteration while preserving practical application capabilities.

## Current assessment

No reviewed project establishes the entire requested combination of Goose, native backend, reactive Wasm frontend, binary resumability, and demonstrated agent-authoring advantages. gweb supplies the closest existing Goose framework; Tern is the closest explicit agent-language positioning; Luna and Sol provide a relevant comparison in a simpler language. Investigate reuse and compare application-level outcomes before committing to a new compiler and runtime.
