# Goose full-stack framework: design, evidence, and plan

**Work tracking:** [burndown.md](burndown.md) is the durable implementation backlog; [responses.md](responses.md) stores answers only when explicitly requested. [par-design-discussion.md](par-design-discussion.md) tracks the Par design discussions. [AGENTS.md](../../AGENTS.md) records the update/pickup workflow.

**Stream foundation:** [stream-runtime.md](stream-runtime.md) records the first composable Goose stream library: owned timers, debounce, sampling, latest joins, bounded zip and latest-only work routing. It runs native/Wasm with a real-browser `/streams` demo and 62 focused checks. Event-stream occurrence semantics remain separate from the implemented scalar staged scheduler; compiler async/stream integration, broader operators and automatic language wiring remain on the backlog.

**Core task foundation:** [task-api.md](task-api.md) now specifies and implements the general typed task runtime (B003), with parallel native/browser HTTP, typed result ownership, fail-fast/collect-all, deadlines and cancellation. Together with the scalar staged scheduler, this supplies the runtime basis for B004 compiler-generated async computations. The full suite passes 383 checks; tasks are not yet GSX async expressions.

**Governing reference:** [solid-compatibility.md](solid-compatibility.md) records Toby's clarified principle: cover the full functionality/general high-level API design of Solid 2.0; consult Leptos for Wasm-specific decisions; use GSX initially and revisit Svelte-style templates later. The current compiler is a subset, with explicit coverage gaps. [Translated examples](../../examples/reactivity/examples/README.md) provide additional runnable targets from Solid's current documentation.

Consolidated discussion record, December 6, 2026. This is the current reference for the project's motivation and direction. The [initial specification](initial-specification.md) preserves the original proposal; its implementation assumptions and size targets are not all validated. [Project notes](project-notes.md) contain related-project research, and the [prototype README](../../examples/interop/README.md) explains how to run the working experiments.

## 1. The main goal

The goal is a full-stack language and framework that:

1. Builds faster than Rust.
2. Runs faster than SolidJS, Svelte and Vue.
3. Is easier for LLMs to write than Rust, avoiding repeated builds to resolve lifetime issues.
4. Is memory safe without a large runtime or garbage collector.

These are targets to validate, not achieved guarantees. SolidJS supplies inspiration and guidance for reactive behavior and high-level APIs; Leptos supplies inspiration and guidance for Wasm engineering. These influences serve the goals rather than define the project's motivation.

Make it easy for LLM coding agents to author complete, fast websites in one simple, concise language, with native server binaries and reactive Wasm browser code.

Goose is interesting because compiler-managed data stacks and inline data offer arena-like allocation and reclamation benefits without handwritten lifetime annotations or a garbage collector. The hope is to spend less time repairing ownership errors than with Rust, while keeping efficient native execution and compact deployments. Fast compilation and straightforward code matter because agents repeatedly edit, compile, and test.

This is the motivating thesis, not a demonstrated advantage over Rust, Go, TypeScript, or existing frameworks. Goose has runtime support, and our framework will need scheduling, memory management, I/O, and a browser bridge. “No GC” does not mean “no runtime” or automatically imply a smaller complete application.

The desired authoring experience includes state, derived values, async data, components, server operations, and event handlers with few concepts and little boilerplate. Evaluate the framework by whether agents can reliably build and change real applications, as well as by execution performance.

## 2. Requirements and decisions so far

- **Browser application logic executes as Wasm compiled from Goose.** Translating the application into JavaScript is not the intended fallback. A thin JavaScript bridge to browser APIs is acceptable.
- **Native server and Wasm client both need ergonomic concurrent operations.** Start independent requests together and join typed results, with Promise.all-style behavior available to application authors.
- **Application authors should not manage worker threads, queues, generation counters, and callback routing.** Those are implementation mechanisms that the prototype currently exposes.
- **Solid JS 2.0 is the desired behavioral reference for the full reactive/async experience.** The native-server/Wasm-client architecture is closer to Leptos.
  Toby reaffirmed this after comparing Svelte 5's async capabilities: use Solid 2.0's async graph behavior as the reference, while leaving template syntax undecided. Async composition should extend through downstream derived computations, rather than stop at explicit paired resources. This selects the behavioral direction, not immediate feature parity or Solid's exact API names.
- **Preserving server-rendered DOM and transferring state efficiently are valuable goals.** Binary resumption has now passed a bounded proof of concept.
- **Request reuse keyed by parameters is a future feature.** Note both in-flight deduplication and completed-result caching; detailed cache design is explicitly deferred.
- **Prototype component syntax is now Solid-style JSX.** Toby asked to begin with that format rather than Svelte templates. The [language prototype](solid-language-prototype.md) uses Goose `fn`/`let`, signals, memos and JSX returns, and generates ordinary Goose. This is a provisional syntax direction, not a commitment to every grammar detail or full Solid compatibility. No exact component grammar from the earlier web conversation was supplied here.
  Signals are now declared with the keyword `signal count = start;`, read as bare names (`count`, `doubled`), and written with ordinary assignment/increment event actions. Toby prefers this signal-native surface to the earlier constructor/getter/setter API. The exact grammar remains provisional. The compiler resolves reads and writes, infers dependencies, rejects writes to props/memos, and rejects old signal-call syntax with an actionable diagnostic.
  **Unified syntax update:** `signal doubled = count * 2` infers a read-only memoized derivation. Use `signal count = untrack(start)` to seed writable state once. `effect(doubled) { value => print(value); }` uses Goose trailing blocks; current bodies are print-only and run after committed view updates. Scalar writes now stage and automatically commit in one browser microtask; `flush()` publishes explicitly and event-expression `latest(...)` previews pending values. Cleanup, held async frames and full async scheduling remain pending. [Language contract](solid-language-prototype.md), [scheduling contract](reactive-scheduling.md).
- **Start with per-page/route Wasm code splitting.** Each page can contain multiple interactive components in one module. Independent island modules and shared compiled libraries are deferred for later feasibility work.

The initial specification's custom event loop, universal static dependency masks, shared-memory islands, tiny loader, 2–8 KB islands, and timeout handoff are proposals, not established capabilities or fixed implementation commitments.

## 3. Solid 2.0 semantics and template syntax are separate choices

**Scope clarification from Toby:** Build general async execution and reactive scheduling machinery, not a customer-specific graph framework. Application graphs are conformance fixtures. The eventual DSL should support ordinary Solid 2.0-style computations and generate their dependency/continuation wiring; authors should never manage node IDs, dependency masks or dispatch switches. The current eight-node scheduler is an experiment, not the chosen production representation. Define the runtime/compiler contract and test varied computations before expanding application examples or choosing markup.

The desired async experience is more than starting two fetches concurrently. A reactive computation can produce an asynchronous value; dependent computations and UI boundaries should handle pending, success, refresh, and error states coherently. The user should not have to manually coordinate loading booleans and stale responses throughout the application.

For example, changing a selected user could start independent profile and order reads, then recompute a total when the required data is available. The framework should manage dependency invalidation, overlapping work, retained values during refresh, coherent commits, and superseded results. Cancellation policy and exactly when errors surface still need specification.

[Solid 2.0's release-candidate description](https://www.solidjs.com/blog/solid-2-0-rc-the-big-reveal/) is a reference for async computations, loading/error/reveal behavior, pending state, batching, and optimistic actions. “All of Solid 2.0” is a product ambition; feature parity has not been scoped or implemented. Actions, optimistic updates, transitions, dynamic component lifetimes, and reveal ordering are substantial work beyond a signal implementation.

Goose does not need literal JavaScript Promise objects. The general runtime now uses typed `Task<T>` handles, owned `Store<T>` cells and a completion/join scheduler on both targets. GSX async-node/suspension syntax is still to be defined and lowered; runtime type names do not settle the final authoring API. [Task contract](task-api.md).

Template syntax does not prevent this model. Svelte templates compile to interactive client code and are not inherently server-side. Its current [await-expression documentation](https://svelte.dev/docs/svelte/await-expressions) describes async script/derived/markup expressions, synchronized updates, and concurrent independent markup awaits, with the documented experimental async setting. Sequential script awaits still express a dependency sequence. A Goose template could similarly read async derived values inside loading/error boundaries.

For our architecture, the server could run the graph, overlap reads, and eventually stream completed boundaries. The client could resume completed state and invalidate/rerun work after interactions. A live native socket or in-progress server task cannot simply be copied into browser memory: handoff needs an explicit continuation, RPC, or restart contract.

Purely static dirty masks may be useful within a component, but full generality requires handling dynamic conditionals, keyed lists, subscriptions, disposal, and async lifetimes. A combination of compiler-known dependencies and runtime instances is a candidate; eliminating all runtime graph machinery is not yet justified.

## 4. Component format: JSX-like versus Svelte-like

**Prototype decision:** Toby subsequently chose Solid-style component functions and JSX for the first language/transpiler implementation. See [solid-language-prototype.md](solid-language-prototype.md). The comparison below records the earlier tradeoffs; it no longer means implementation is waiting on a syntax choice.

| Choice | Attraction | Concern |
|---|---|---|
| JSX/TSX-like Goose components | Ordinary expression composition; easy to pass, return, and nest UI; matches Toby's preferred composition model | Requires a new Goose markup grammar; familiar JSX may make agents accidentally emit React patterns |
| Svelte-like script plus template | A continuous readable HTML structure; familiar to Svelte, Vue, and PHP authors; separates most logic from markup | Snippets can feel like an inversion of ordinary composition; agents may insert JavaScript or assume Svelte semantics inside Goose code |

Toby finds JSX composition easy and Svelte snippets comparatively awkward, while recognizing the readability and authoring appeal of a large HTML-like template. That tension remains unresolved. See [Svelte snippets](https://svelte.dev/docs/svelte/snippet) for the composition mechanism being discussed.

LLM familiarity is useful but can also cause semantic confusion, just as React patterns can leak into Solid code. A familiar surface does not guarantee correct generated Goose. Whichever syntax we choose needs a small coherent model, clear examples, precise diagnostics, and evaluation using actual agent tasks.

Choose async/reactive semantics before committing to syntax. Compare the same small examples in both styles: reusable composition, a keyed list, an async derived value, a loading/error boundary, and a server operation. Examples written before that decision should be labeled illustrative.

## 5. Comparison with gweb

[gweb](https://github.com/josephheinz/gweb), inspected at release v1.8.8 / commit `1ab4cd1`, is the closest existing Goose framework found. It has not been built or tested here.

| Area | gweb as inspected | Our direction/status |
|---|---|---|
| Server | Native Goose; routes, SSR, forms and practical application features | Native Goose demonstrated; production framework still to build |
| Components | `.gshtml`, script plus HTML-like template, Goose client subset | Syntax undecided; Goose app logic compiled to Wasm is required |
| Reactivity | State/computed declarations, dependency masks, targeted DOM updates | Solid 2.0-style async semantics desired; no reactive runtime yet |
| Client execution | Generated JavaScript | Goose-to-Wasm prototype works |
| Activation | Ordinary components resume JSON state on first event; lifecycle/watch/store behavior can activate eagerly | Fixed binary image copied into Wasm without rebuilding initial DOM in the tested schema |
| Async behavior | Async HTTP event handlers; fragment request handling | Unified async derivations, coherent pending/error behavior, and tasks across targets are desired |
| Practical maturity | Navigation, sessions/CSRF, database integrations, tooling and tests | Experimental prototypes, not a deployable framework |

gweb already overlaps with important parts of the original idea, including resumability and fine-grained updates. Its inspected client subset has limits such as 31 reactive names per component, one array state declaration, and restrictions on language constructs. JavaScript number representation also matters for large integers.

On the specific `load()` question: the native Goose environment supplies threads and blocking HTTP operations, so a developer can manually start workers and collect several results inside a load operation. gweb's inspected page `load → template → layout` path does not itself supply a Promise.all-like API or automatically parallelize independent reads. Its JavaScript async event handlers do not imply equivalent server-side async syntax. Multiple requests are possible; ergonomic, unified concurrency is the gap we discussed.

The template format is not the reason for that gap. We could use a template format while implementing a different task/reactive system. Likewise, choosing JSX would not automatically provide Solid's behavior.

### HTTP and event-loop architecture

The inspected gweb server uses goose-net's C HTTP/socket support with Goose routing and handlers. Each HTTP worker owns a connection loop over a shared listening socket. That loop uses POSIX `poll()` to watch the listener and its established connections, buffer incoming request bytes, enforce limits/timeouts, and return a ready request to Goose. It supports keep-alive and optional upload spooling. The inspected implementation uses `poll()`, not libuv or io_uring.

Once a request is ready, the worker calls the application dispatcher synchronously. Generated page routes call `load()` and then render the reply. While that handler performs a blocking database/HTTP call or waits for manually spawned tasks, the worker does not return to its connection loop. Other workers can continue, but other connections assigned to this worker wait. Socket-read multiplexing and asynchronous application execution are separate capabilities.

Accepted sockets are configured for blocking sends with a send timeout; request reads use the loop's readiness handling. Normal response writes can occupy the worker too. The manual `stream_begin/write/end` API explicitly holds its worker until the stream ends. Separately, subscription streams and WebSockets can detach into a hub whose dedicated poll thread performs queued connection I/O. That hub is useful infrastructure, but is not a general scheduler for arbitrary page-loader continuations. Generated supervisors also restart aborted workers and attempt an error reply.

| Concern | Inspected gweb behavior | Desired framework behavior |
|---|---|---|
| Inbound connections | Per-worker poll loop, buffered requests, keep-alive | Existing HTTP machinery may be reusable |
| Backend reads within a page | Synchronous handler; manual worker concurrency possible | Typed concurrent tasks without application-managed threads/queues |
| Waiting for I/O | Handler occupies its worker | Eventually suspend request/task state so a small worker set can progress other ready work |
| Response streaming | Explicit chunk writes hold worker; detached hub for long-lived push | Async UI boundaries drive shell/chunk emission, with backpressure and cancellation |
| Native/client semantics | No shared reactive task contract supplied by the HTTP loop | Consistent task and async-derived behavior on native and Wasm targets |

We have chosen libuv for a separate first native reactor and implemented nonblocking inbound/outbound TCP, timer/completion dispatch into Goose, deadlines, disconnect cancellation, bounded writes/queues, and bounded offloading of blocking work. See [server-architecture.md](server-architecture.md) for the specification, current HTTP restrictions, and production requirements. It does not replace the existing six-worker browser/resumption demo server or supply the final typed async API. We have not load-tested gweb or demonstrated a throughput advantage over it.

Source anchors in the locally inspected checkout: [gweb worker loop](../../.tools/research/gweb/gweb.goose), [route/worker generation](../../.tools/research/gweb/cli/gweb.goose), [manual streaming](../../.tools/research/gweb/http/stream.goose), [C connection loop](../../.tools/research/goose-net/src/loop.c), and [hub API](../../.tools/research/goose-net/hub.goose). These research checkouts are locally installed and ignored; upstream projects are linked above and in the prototype documentation.

## 6. Compiler architecture and local build speed

There are two distinct compiler paths in this prototype:

| Target | Actual path |
|---|---|
| Native | Upstream Goose v2026.5 → generated C → local GCC 13.3.0 → native executable |
| Browser | Independent goose-to-wasm v2026.5-2 (`goosew`) → its own parsing, analysis, optimization and direct Wasm binary emission |

The Wasm application build does not go through C or LLVM. The downloaded `goosew` compiler is itself implemented in Goose and bootstrapped through C; its release binary was built using Clang. That describes how the compiler executable was produced, not the per-application Wasm compilation path. Binaryen `wasm-opt` is an optional later optimization step.

Warm-cache local measurements, median of three serial invocations after warmup, on the shared WSL2 host:

| Program | Typecheck | Development native build | Optimized native build |
|---|---:|---:|---:|
| HTTP server | 31.9 ms | 219.4 ms | 330.3 ms |
| Native concurrent client | 66.1 ms | 335.5 ms | 742.9 ms |

The browser application built directly to Wasm in 18.2 ms. These are small-program results, not cold-install timings or evidence of large-application scaling. Upstream Goose `-O0` does not necessarily disable C optimization; `--debug` is the measured development mode. Commands and samples are in [build-times.json](../../results/build-times.json).

## 7. Working concurrency prototype

The [prototype](../../examples/interop/README.md) compiles browser application logic from Goose, runs a native Goose HTTP server, and demonstrates persistent state, DOM updates, two overlapping requests, retained response buffers, errors, cancellation, stale/duplicate response rejection, and explicit capacity/bounds failures.

The start/join machinery is actual application code in [app.goose](../../examples/interop/app.goose), [join.goose](../../examples/interop/join.goose), and [native-join.goose](../../examples/interop/native-join.goose):

1. Begin a new generation and clear the two completion bits.
2. Dispatch both requests before waiting for either.
3. On completion, reject stale generations and duplicate slots; retain/validate the result.
4. Mark the corresponding completion bit.
5. Once both bits are present, produce the combined result.

The browser uses asynchronous fetch through the host bridge; the native example uses workers and typed messages. The test server uses six blocking accept workers, each serving one connection at a time. This is a straightforward demonstration, not a production event scheduler.

With 300 ms and 500 ms endpoints, the initially recorded join times were about 501 ms natively and 505–506 ms in browsers. Tests check actual backend request overlap. This establishes concurrent waiting rather than a broad performance advantage.

This explicit pair state machine is not yet an ergonomic task API or Solid-style reactive graph. It waits for both results and records failure; exact Promise.all fail-fast and cancellation semantics remain to be chosen.

## 8. Why the Wasm module is that size

The diagnostic concurrency application is **127,294 bytes raw** / **42,284 bytes gzip** using the size report's consistent compression method. About 68,270 bytes are JSON function bodies, 18,618 standard-library function bodies, and 13,929 static data. There are no debug sections to strip. A configured 16 MiB maximum memory does not mean a 16 MiB download.

The JSON implementation is written in Goose, not a C parser pulled into this direct-Wasm build. A general tree parser includes nested values, escaped Unicode, floating-point numbers, exponent handling, and accurate number conversion even when our application expects an integer and a label.

The compiler already eliminates unreachable functions. It cannot remove valid input branches of a general parser merely because this application usually receives simple JSON. A streaming or schema-specific decoder can avoid constructing a full tree while retaining the required protocol behavior.

There is also real compiler optimization headroom: an 11,136-byte floating-point table survives an unused standard-library import, indicating incomplete pruning of static data. Binaryen reduces the original module to 86,906 bytes. A streaming JSON reader without diagnostics plus Binaryen produces an experimental 55,976-byte module / 24,482 bytes gzip. Those variants passed Node behavioral checks, not the full browser suite, and have not replaced the original demo.

Minimal counter/DOM probes can be under 1 KB, but adding ordinary formatting and libraries changes the picture substantially. The original 2–8 KB complete-island target remains unproven. Details and reproduction: [Wasm size analysis](../../results/wasm-size-analysis.md).

## 9. Can the JSON library be a separately loaded module?

**Current decision: split application Wasm per page/route, not per island.** Multiple interactive regions on a page can share one module; this does not prevent component boundaries or fine-grained updates. Useful-library costs measured so far weaken the original assumption that every independent island would be only 2–8 KB simply because Goose has no GC.

Shared Wasm libraries and independent island modules are not ruled out by Wasm itself, but the current compiler does not supply the coordinated linking and memory ABI needed for our intended design. Defer that work. Revisit whether code can be partitioned and loaded independently, what support the toolchain needs, and whether measured download/startup savings justify it. December 7: the [filesystem page build](routing.md) now generates a separate module/state handoff for each interactive GSX route and omits Wasm from static routes. Client-router lazy navigation and deployment packaging remain follow-ups.

December17 follow-up: per-route output is still the current implementation, but
need not remain the network bundle boundary. B029 will compare app-wide and
route-group static bundles against per-route delivery for first-load and
multi-route traffic; B035 retains separate dynamic-library/island feasibility.
See [browser Wasm delivery](browser-wasm-delivery.md). No packaging change is
implemented by that review direction.

## 10. Binary state transfer and resumption

The [resumption experiment](../../results/resumption.md) tests the proposed native-to-browser linear-memory transfer rather than assuming matching layouts.

The server renders HTML from a versioned Goose snapshot and embeds that same snapshot's bytes as base64. The bridge decodes the transport, instantiates Wasm, and performs one bulk copy directly into final typed application storage. Goose validates the image before activation. Initial DOM nodes are retained, and subsequent events update only the relevant UI.

Established by the recorded tests:

- A fixed integer/array schema has identical 1,304-byte images on the tested native and Wasm targets.
- Chromium and Firefox preserve initial DOM node identities, user input typed before activation, and focus.
- Activation performs no JSON parsing, initial DOM rendering, tree walk, or client data initialization in the tested path.
- Browser mutations round-trip back to native Goose, including integers larger than JavaScript's exact Number range.
- Truncated/extended images, invalid schema identifiers, excessive lengths/counts, and duplicate IDs are rejected before activation.
- The separate resumption module is 19,723 bytes raw. The combined concurrency and resumption suites passed 50 checks.

This proves a bounded integer/fixed-array schema, not arbitrary native Goose object images. The example has at most 16 items with 64-byte label slots; it does not establish movable slices, pointers, variable-size reference graphs, or cross-version ABI compatibility.

One bulk JS-to-Wasm copy is **O(N)** plus validation. Transport decoding and other network/browser copies still exist; this is not zero-copy end to end. Base64 expands the 1,304-byte image to 1,740 characters, and unused fixed capacity can outweigh JSON savings. Tiny measured copy timings are not evidence of a meaningful application speedup.

The demo binds explicit DOM IDs. A framework still needs generated binding metadata and general event/lifecycle handling. Binary data resumption does not automatically solve code loading, dynamic dependency restoration, or streaming handoff.

## 11. Strings: UTF-8 versus JavaScript UTF-16

Goose byte strings and Rust strings conventionally use UTF-8. JavaScript strings expose UTF-16 code units, so passing text to DOM APIs generally involves decoding and constructing a JavaScript string. [wasm-bindgen's string documentation](https://wasm-bindgen.github.io/wasm-bindgen/reference/types/str.html) describes the corresponding boundary for Rust.

A dedicated UTF-16 UI text representation is possible, but changing Goose strings globally would affect literals, libraries, indexing, and server-side I/O. A `Uint16Array` is still not a JavaScript string; constructing the host string can require allocation/copying, and non-BMP characters still use surrogate pairs. Engines can also use narrower internal storage for some strings.

Our binary resumption path already avoids decoding all restored labels into JavaScript: the server-rendered DOM contains the initial text. Only subsequent text updates need conversion. Keep UTF-8 initially, measure text-heavy boundaries, and consider batching, static string handles, or an optional UI text type if measurements justify it. We have not established string conversion as a dominant Leptos bottleneck.

## 12. Other work and possible foundations

Independent work exists outside the upstream Goose project:

- [mewhhaha/goose-to-wasm](https://github.com/mewhhaha/goose-to-wasm): the direct Wasm compiler used successfully for our local source builds. It is an independent implementation tracking Goose, not the upstream compiler with a target switch.
- [nenaaki/goose-wasm](https://github.com/nenaaki/goose-wasm): an alternative approach reusing the upstream frontend and exploring multi-memory.
- [compusophy/goose-wasm](https://github.com/compusophy/goose-wasm): C-to-Wasm/runtime work. We ran third-party prebuilt benchmark modules; this established execution, not a locally reproduced build or controlled native/Wasm comparison.

Additional research found 32-bit fixed-stack and browser graphics experiments. Those are context, not interchangeable production toolchains. The direct compiler is our demonstrated foundation so far; language compatibility, memory limits, maintenance, and Safari coverage remain risks.

Related framework/language comparisons are recorded in [project notes](project-notes.md): [Goose Web](https://github.com/aurthurm/goose-web) for native web infrastructure; [Tern](https://ternlang.dev/agents/) for explicit agent-oriented language design; [MoonBit](https://docs.moonbitlang.com/en/stable/language/index.html) and [Luna/Sol](https://github.com/mizchi/luna.mbt) for another simpler-language/reactive UI ecosystem; and [Leptos](https://github.com/leptos-rs/leptos) for native-server/Wasm-client architecture. Their published performance claims have not been reproduced here. No reviewed project establishes the entire proposed combination or its agent-authoring advantages.

## 13. Limits that affect viability

The Wasm compiler uses checked fixed data regions within a configured 16 MiB maximum in this prototype. A region can exhaust before the entire memory is full. We have not demonstrated a general relocating allocator. Tested repeated operations reuse warmed memory, but linear memory retains its high-water size and this does not prove all application lifetimes are correct. An abort is fatal to the tested instance; recovery would replace it.

Native and browser compiler implementations may differ in supported constructs and layouts. General resumption needs an explicit versioned ABI, not unchecked assumptions about struct bytes. Shared-memory module splitting and cross-island ownership remain open.

Chromium and Firefox have been exercised; Safari, mobile hardware, real external APIs, sustained load, production security, broad language conformance, and full application ergonomics have not. The working experiments validate important machinery, not a production framework.

## 14. Proposed next steps

**Language prototype:** [solid-language-prototype.md](solid-language-prototype.md) now implements basic Solid-style signal/memo components, static composition, generated dependency wiring, native SSR and Wasm resumption. Async language lowering is still pending; the compiler has not yet absorbed the earlier async graph/runtime tests.

**Implemented slice:** [reactive-slice.md](reactive-slice.md) records a plain-Goose typed paired resource, customer selection, coherent refresh/error behavior, native SSR and Wasm resumption. It is the first concrete part of steps 1–2 below, not a general signal graph or final task API. Component syntax remains undecided.

**Graph continuation:** [async-graph.md](async-graph.md) now records an explicitly wired dependency scheduler with typed payloads, pure derived nodes feeding async work, a coherent display boundary, and independent resource scopes. It runs on native Goose and Wasm. Automatic dependency discovery, selective invalidation and the authoring API remain open; it is not full Solid 2.0 parity.

These are a recommended sequence, not features already implemented:

1. **Specify a small cross-target task contract.** Define start/join, typed success/error, fail-fast versus collect-all, cancellation, supersession, and result lifetimes. Wrap the existing machinery so application authors do not write generation counters or queues.
2. **Build a minimal reactive async slice.** A changing input starts two independent reads, drives a derived value, preserves or replaces stale UI according to an explicit rule, exposes pending/error state, and prevents obsolete commits. Exercise dynamic disposal as well as the happy path.
3. **Choose syntax with real examples and agent trials.** Implement equivalent compositions in a template and JSX-like sketch; evaluate correctness, readability, and repair cycles before building a large parser.
4. **Generalize resumption only as needed.** Add generated DOM bindings and a versioned bounded variable-size representation with validated offsets. Test capacity, corrupted images, Unicode, and native/browser round trips.
5. **Turn the slice into a representative app.** Include forms, keyed lists, navigation, server operations, database reads, refresh/error recovery, and deployment. Compare equivalent behavior with gweb and Leptos or another established framework.
6. **Add page/route code splitting, then evaluate streaming and handoff.** Start with one application Wasm module per page. Revisit independent island code and shared modules later using measured application needs and toolchain feasibility. Keep parameter-keyed request reuse on the future-feature list.

Track acceptance checks, time to a working change, generated/repair tokens, compiler repair cycles, source size, and reviewer effort. Measure cold and warm builds separately; measure total browser bytes including JS and state, startup/first interaction, updates, memory, and server concurrency. The central viability question is whether the complete experience is simpler for an agent while remaining competitive for users.

## 15. Reproduce the current experiments

From this directory on Linux x64 with GCC, Python 3, and Node/npm:

```bash
bash scripts/install-toolchain.sh
python3 scripts/build-interop.py
npm ci
make run-interop
```

Open `http://127.0.0.1:5576` for concurrent requests and `/resume` for binary resumption. Browser installation, tests, source responsibilities, and limitations are in the [prototype README](../../examples/interop/README.md). The reports are [native benchmarks](../../results/native-benchmarks.md), [Wasm size](../../results/wasm-size-analysis.md), and [resumption](../../results/resumption.md). These are recorded results; this documentation update does not claim a new test run.

## Typed server-function direction, December 9

Toby accepted the Solid 2 server-function model: one explicit server-only function becomes a local in-process native/SSR call and a generated typed HTTP reference in browser Wasm. Its result feeds ordinary async signals; native helpers/drivers/secrets remain server-only. [Contract, provisional syntax and first implementation scope](server-functions.md), tracked by B016. Reads and explicitly invoked mutations retain distinct retry/revalidation contracts. Shared codecs, request validation and authorization must be enforced on the server; cancellation is best-effort through actual transport/driver capabilities. No database/ORM/auth provider or general closure transport is selected.

## Agent authoring, diagnostics and styling, December 10

**Motivation:** LLM authoring is the first goal on the landing page and README. Concise, predictable full-stack code and fewer compiler repair cycles guide language, tooling and styling choices. Build speed, browser performance and the memory model support that goal; the goals remain targets rather than guarantees.

**Requested diagnostics direction (B084, not implemented):** Follow [Solid's agent guidance](https://docs.solidjs.com/guides/ai-tools/) by attaching a stable code, original source location and a short repair-guide pointer to a diagnostic. Solid documents runtime diagnostics with version-matched packaged repair guides; we would apply the pattern to transpiler failures as well. Ship the guide with the compiler so an offline agent receives advice for the actual installed version. Each entry should explain the violated rule, show the smallest supported correction and identify profile limits. Link to tested source examples through B001. A compact syntax/limitations reference should help prevent React, Solid 1.x or unsupported Goose assumptions. Machine-readable output is a follow-up design choice, not an existing CLI option. Do not replace precise errors with generic prompts or flood every failure with the entire guide.

**Styling discussion (B092, proposal):** The layer Toby is describing is a headless behavior/accessibility layer. [shadcn supports both Radix and Base UI primitives](https://ui.shadcn.com/docs/changelog/2026-01-base-ui), underneath a consistent component API. That distinction is useful for us: define and test keyboard handling, focus ownership/restoration, semantics, dismissal and cleanup separately from colors, spacing and typography. Native HTML controls should supply behavior where sufficient. These React implementations are references, not drop-in Goose/Wasm libraries; a full native component suite remains unimplemented.

The recommended starting point is reusable GSX components with ordinary CSS, semantic classes and shared CSS-variable tokens. [shadcn's own theming uses semantic CSS variables](https://ui.shadcn.com/docs/theming); those concepts do not require adopting utility classes throughout application markup. Favor readable component contracts and small, reusable styles rather than a new styling language. Decide CSS isolation, asset imports and override conventions when this work is picked up. Keep optional Tailwind integration possible without building a replacement Tailwind compiler.

This preference has a tradeoff: [utility classes keep styling beside markup](https://tailwindcss.com/docs/styling-with-utility-classes) and give agents a familiar vocabulary. Semantic CSS reduces repeated markup but can require another file and expose cascade/selector coupling. Shorter GSX alone does not establish fewer total tokens or fewer mistakes. Use B033 trials on a representative UI to compare required context, repair cycles, consistency, customization effort and delivered CSS. This is a design proposal, not a settled styling API or authorization to build the component library.

### Colocated CSS and integrated framework direction, December 10

Toby requests investigating ordinary CSS authored in the same source file as its component, so agents can read behavior, markup and styling together without repeating utility-class lists. B092 now includes style blocks versus compiler-extracted/scoped approaches, shared/global escape hatches, theming, dynamic values and route-level CSS packaging. Vue/Angular single-file styling and Solid ecosystem approaches are references to examine during design; no syntax or scoping mechanism is chosen yet. Colocation does not require runtime style injection.

The product direction is **batteries included**: a coherent supported full-stack experience, in the spirit of SolidStart, with less per-project assembly. B093 will define the defaults and integrations; it does not expand the agreed preview gates automatically or require reimplementing suitable existing libraries. B017 additionally records type-safe routing derived from the filesystem: checked link/navigation destinations and typed path/search parameters, regenerated with route changes, plus runtime validation of URL inputs. This is queued work, not a claim about the current static router.

### Minimal authoring surface and CSS decision, December 10

Toby rejects Less, Sass and SCSS, including optional integrations. Existing styles should be translated to standard CSS during migration. Ordinary CSS is the canonical styling language; component colocation/scoping syntax remains open. Theme tokens mean a small documented set of standard CSS custom properties (shared colors, spacing, typography), not another language or a requirement to abstract every declaration.

The governing preference applies across Gandr: one canonical way to express a task, with at most a second for a justified distinct need, and the smallest practical language/API surface. Avoid accumulating equivalent authoring modes or preserving migration syntax. This aims to reduce required agent context and repair cycles; it is not a claim that all existing language features have already been consolidated.

B091 now starts with the Goose foundation and explicit upstream Why Goose/Features links, followed by a few ordinary Goose examples before Gandr concepts. Explain compiler-managed data stacks, scope reclamation and inline values accurately: these are not merely conventional call-stack locals. Source-backed executable introductory examples remain queued; the existing getting-started page can link upstream immediately.

### Static styles, reactive classes and CSS selectors, December 10

**Agreed direction (B092, not implemented):** Toby clarified that the unwanted programmatic styling is rewriting stylesheet declarations/rules during application execution. Keep definitions static; use reactive addition/removal of semantic element classes for finite UI states. Theme variants can select predefined classes as well. Native hover/focus/disabled and responsive behavior should stay in CSS where applicable. This does not select a class-binding syntax yet. Genuinely continuous values (drag coordinates, arbitrary user colors, progress) remain an explicit design question rather than assuming every possible value needs a generated class or silently adding a second styling language.

Preserve ordinary CSS authoring: descendant, direct-child and sibling combinators; structural pseudo-classes such as :first-child/:nth-child; inheritance; the cascade; and standard nesting as appropriate to the supported browser policy. A parent semantic class can describe a layout/state for its children, avoiding repetitive utility lists on every child. Do not flatten such relationships into authored per-element classes or require an additional styled-component API. Components can still encapsulate reusable markup and ordinary styles.

**Performance distinction:** this is a preference for concise, understandable agent-authored code. Parent/child selectors are not inherently faster than simple classes. A class change on an ancestor may affect many descendants; costs depend on selector matching, invalidation scope, layout and paint. Prefer shallow intentional selectors and narrowly scoped updates; measure real workloads before asserting a gain. [Browser guidance](https://web.dev/articles/reduce-the-scope-and-complexity-of-style-calculations). Inheritance is property-specific; descendant selectors matching children are distinct from properties inheriting automatically.

**Still open:** file versus component scope; how parent styles may intentionally reach child-component DOM; inheritance/theme tokens across boundaries; and isolation/global override rules. A scoping transformation must preserve standard selector/cascade behavior within its documented domain, including specificity and structural pseudo-classes, without introducing extra wrapper elements that change child relationships. The compiler must not claim both unrestricted global selectors and automatic cross-component isolation without defining that boundary.

### CSS authoring assertion and inherited style dependencies, December 10

**Decision:** Toby chooses ordinary CSS as the agent-authoring approach. Treat its readability/conciseness benefit as a working design assertion; do not require CSS-versus-Tailwind experiments or agent trials to adopt it. This supersedes the earlier proposed B092 comparison gate. B033's broader language/framework trials remain separate, as do actual browser performance and correctness checks.

**Current question:** should styling established higher in the component hierarchy be visible/checked like inherited state and values? B011 already accepts explicit typed `from (...)` requirements for inherited component inputs. Explore reusing that mechanism only for genuinely required theme/style contracts, rather than treating every inherited CSS property or matched selector as a language-level dependency.

**Proposal, not accepted:** provide a standard application theme and ordinary CSS inheritance/custom properties for routine styling. A component with its own defaults/fallbacks remains independently usable. A component requiring a specialized theme may declare a named contract supplied by an enclosing provider; check the contract's availability, declared token names and supported value categories without inventing a second context system. Missing required contracts should fail composition checks. Provider declaration/selection, stylesheet ownership, token schema and CSS mapping are still unspecified; do not add syntax during this discussion.

The browser still resolves the cascade. Declaring a theme contract does not prove a final computed color or resolve every selector at compile time: states, media queries, external styles and runtime values affect results. CSS follows the rendered DOM hierarchy, while `from` follows component/provider ownership. Portals or other reparenting can separate these trees, so any required theme propagation across those boundaries needs an explicit contract rather than assuming lexical ancestry provides CSS inheritance. Ordinary selector reach across components remains a separate scoping decision. This discussion does not implement typed themes or expand authoring syntax.

### Checked CSS dependencies — discussion reopened December 14 (B092/B084)

Toby asks whether component styling can expose compile-checked required custom
properties and detect class names without declarations. Recommended proposal,
not accepted syntax or implementation: retain ordinary CSS and add bounded
component stylesheet/dependency checks. Required theme contracts can declare
custom-property names and value categories; optional properties can have
fallbacks. Check declared provider availability during known composition and
validate statically known assignments, without claiming to prove final computed
styles. Standard CSS @property can express registered value categories,
inheritance and defaults; it does not mean an ancestor is required to supply a
value. Reuse that vocabulary where useful instead of duplicating type metadata.

For classes, check literal names and statically enumerable reactive alternatives
against the component's declared local/shared stylesheet dependencies. An
unknown name can warn with a likely correction; strict errors should apply only
to a defined closed styling contract. Global/shared styles, third-party classes
and deliberate behavior/test markers need explicit documented treatment; a
class need not have a CSS rule to be legitimate. Dynamically constructed names
cannot be fully checked without restricting them. A class token occurring in a
selector does not prove that selector matches the rendered element.

Do not require every class to be declared in the same component or turn all
inherited CSS into a component input. Preserve normal selectors/cascade and
separate component/provider ancestry from rendered-DOM inheritance, including
portals. Token/provider/class dependency syntax, scoping boundaries and the
initial diagnostic severity remain open. No new styling checker or syntax is
implemented by this discussion.

References: [CSS @property](https://developer.mozilla.org/en-US/docs/Web/CSS/Reference/At-rules/@property)
and [custom-property inheritance](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Cascading_variables/Using_custom_properties).

### Compiler and lint guardrails for agents, December 10

**Design assertion accepted:** Toby believes static typing and src/compiler/linter warnings and errors substantially help LLM agents find and repair issues during authoring. Make that an explicit website assertion alongside the minimal-language preference. Prioritize feedback that is both fast and thorough: original source locations, violated rules, stable diagnostic identities, actionable supported fixes, clear warning/error distinctions and links to version-matched guidance. Favor incremental checks and a shared rule catalog rather than multiple conflicting validators. This is a design premise, not a measured productivity claim, permission to expand the syntax, or a claim of complete static verification. B084 owns diagnostic/lint requirements; B045 owns iteration/invalidation work. Required inherited input/style checks should reuse these foundations as their contracts become defined.

**Minimal authoring effort clarification, December 10:** minimize both the language vocabulary/keywords and the bookkeeping required to satisfy language rules, such as manual lifetime annotations. Prefer a canonical concise form; do not equate static guardrails with adding a complex type-system surface. This is an agent-authoring design assertion, not a new compiler capability.
