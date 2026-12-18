## Gandr Reactive Full-Stack Architecture Specification

**Status:** This is the original proposal, not a description of the implemented system. See [design-and-plan.md](design-and-plan.md) for current decisions, measured results, corrections to compiler/runtime assumptions, and open design questions. In particular, the working browser compiler emits Wasm directly; shared-memory islands and the size/loader targets below remain unvalidated.

### Primary motivation

The primary goal is to make it easy for LLM coding agents to author complete, fast websites in one simple, concise language: native server binaries and compact reactive browser clients, with fast feedback and few compiler repair cycles. Goose is attractive because its compiler-managed data stacks and inline layouts offer arena-like allocation benefits without handwritten lifetime annotations or a garbage collector. The proposed framework features serve this goal; their value should be judged against it.

See [project-notes.md](project-notes.md) for the motivating thesis, evaluation criteria, and related projects. Performance, build-speed, and bundle-size advantages remain hypotheses to measure on representative applications.

### 1. Core Target & Language Model

* **Host Language:** **Goose** (stack-only, zero-heap, zero-GC, pointer-free inline data layout with relative byte offsets, compiling to C).
* **Frontend / Backend Split:**
* **Server Target:** Native C (`io_uring` / `libuv` event loop) linked via Goose `extern fn` C FFI.
* **Client Target:** WebAssembly (`C -> Wasm`) compiled without a heap allocator or runtime, using a thin bespoke JS glue layer (<1 KB global loader + batched DOM patcher).


* **Language Ergonomics ("Gandr"):** Thin syntactic-sugar transpiler inspired by SolidJS 2.0 (fine-grained `signal`, `memo`, unified async graph nodes) and Qwik (`$` lazy execution boundaries).

---

### 2. Reactive State & Async Graph Semantics

* **Required Concurrency API:** Promise.all-style start-and-join behavior must be available in both native server and Wasm client code, without application authors managing workers or message queues. The first implementation may use straightforward dispatch; automatic loader-graph scheduling is a later optimization.
* **Future Request Reuse:** Support parameter-based reuse of identical read operations, distinguishing in-flight deduplication from completed-result caching. Reuse must respect authorization and tenant scope; caching policy and API remain to be designed.
* **Static Dependency Analysis:** Whole-program/component AST analysis lowers reactive reads/writes into direct C struct field offsets and static update functions with bitfield dirty masks (`dirty_mask`)—eliminating runtime subscriber hash/slot maps.
* **Solid 2.0-Style Async Nodes (`AsyncNode`):**
* Compiled to flat, fixed-layout inline structs (`generation: u32`, `has_value: bool`, `is_pending: bool`, `has_error: bool`, inline payload).
* Holds stale values on refresh (`has_value == true && is_pending == true`), cancels out-of-order responses via generation checks (`gen != node.generation`), and compiles multi-step `await` chains into explicit stack-allocated state-machine enums.



---

### 3. Server Execution, Streaming & Deadline Handoff

**Current implementation:** [server-architecture.md](server-architecture.md) specifies the chosen libuv reactor and its first working Goose/C implementation. It implements yielding transport/task completion, not the compiler-generated loader graph, UI streaming, or handoff described below. Production HTTP and adapter requirements are explicit there.

* **Custom Event-Loop Fan-Out:** `@server` async loaders are topologically sorted at compile time. All independent loaders fire concurrently on tick zero via non-blocking C event-loop callbacks, writing resolved results into pre-allocated per-request Goose frames.
* **Out-of-Order HTML Streaming:**
* Initial HTTP response flushes the static HTML shell immediately with numbered placeholder holes (`<div id="g-hole-N">`).
* As backend tasks complete out of order, the server streams `<template id="g-tpl-N">` chunks paired with inline swap calls (`$gSwap(N, stateB64)`) to backfill holes and register state slices atomically.
* Nested `<Suspense>` holes resolved before their parent are buffered in the parent frame and flushed together when the parent completes.


* **Timeout-Based Server-to-Client Handoff:**
* `@server(timeout = Xms, handoff = client)` enforces a strict server deadline timer.
* If a loader exceeds its latency budget, the server cancels the internal backend read, closes the HTTP stream early, and marks the node `handoff_active = true`, delegating direct RPC fetch takeover to the browser.



---

### 4. Client Resumability & Two-Tier Wasm Code Splitting

* **Qwik-Style Resumability (No Hydration):**
* Client `.wasm` bundles omit initial DOM-building/SSR view code, shipping only `$` event handlers and dirty-node DOM patchers.
* Server-rendered state is transferred as versioned binary images with a layout validated for both targets, then bulk-copied into client Wasm memory in $O(N)$ plus validation, without JSON parsing. A fixed integer/array schema has passed the [binary resumption test](../../results/resumption.md); variable-size/reference-containing images remain to be validated. DOM bindings are separate compiler-generated metadata; the prototype uses explicit IDs without an initial tree walk.


* **Current Code-Splitting Direction:** Separate application `.wasm` bundles per page/route; components within that page initially share a module. This remains to be implemented.
* **Deferred Island Splitting:** Revisit independent island modules and shared libraries/memory later. The current compiler does not provide the required coordinated linking setup, and measured library costs do not establish the original 2–8 KB island target. Shared-module partitioning is a future feasibility question, not a requirement for the first framework version.


* **Batched DOM FFI Bridge:** Dirty DOM mutations coalesce per animation frame into a shared linear-memory command buffer flushed to JS in a single boundary crossing.

---

### 5. Recommended Implementation Sequence

**Priority update:** Before the phases below, validate locally compiled Goose running as browser Wasm with persistent event-driven state, a DOM bridge, and concurrent asynchronous reads. Wasm application execution is a core requirement; generating JavaScript application logic is not the intended fallback. See the concurrency and Wasm priorities in [project-notes.md](project-notes.md).

1. **Phase 1 (MVP):** Build the Gandr AST parser, static dependency graph lowerer, and unified hydration prototype with the batched linear-memory Wasm DOM bridge.
2. **Phase 2 (Server Streaming):** Integrate the C event loop (`io_uring`/`libuv`), concurrent `@server` fan-out, out-of-order `<template>` hole streaming, and timeout handoff RPCs.
3. **Phase 3 (Resumability & Splitting):** Generalize validated binary state resumption and add page/route `.wasm` code splitting. Revisit island code separation and shared-module feasibility later.
