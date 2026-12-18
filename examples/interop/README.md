# Original native/Wasm interop example

The project's [landing/docs site](../../website/README.md) is now authored in GSX and served by the native reactor at `/` and `/docs`. It uses generated Wasm for a live signal counter and example selector. Build with `python3 scripts/build-reactor.py`; test with `npm test -- --site-only`. Source views are available at `/source`.

The [general typed task API](../../docs/design/task-api.md) is implemented in `tasks/async_tasks.goose`, with real native/browser HTTP examples at `/typed-tasks` on the reactor server. It supports typed results, parallel joins, fail-fast/collect-all, deadlines, cancellation and stale-result protection. After `python3 scripts/build-reactor.py`, run `npm test -- --tasks-only` (74 checks). These are runtime APIs; GSX async lowering is next.

The core GSX compiler now implements [scalar staged scheduling](../../docs/design/reactive-scheduling.md): committed reads, queued compound/updater writes, automatic browser microtask batching, source/host `flush()` and event-expression `latest(...)` previews. [Scheduling.gsx](../reactivity/Scheduling.gsx) is the conformance source. Run `npm test -- --solid-only` after rebuilding the reactor; held async frames and general effect cleanup remain follow-up work.

The [owned stream runtime](../../docs/design/stream-runtime.md) adds a plain-Goose operator library and `/streams` demo on the reactor server (port 5575). It implements interval, debounce, sampling, with-latest, combine-latest, bounded zip and latest-only work routing, with native/Wasm and Chromium/Firefox checks. Build via `python3 scripts/build-reactor.py` from the repository root, then test with `npm test -- --streams-only`. General GSX stream lowering and a live native libuv stream timer adapter remain follow-up work.

This prototype compiles application logic written in Goose into a browser Wasm module and runs a native Goose server. It demonstrates persistent state, DOM interaction, overlapping HTTP reads, JSON parsing, retained variable-size data, cancellation, and explicit result joining. It uses [goose-to-wasm v2026.5-2](https://github.com/mewhhaha/goose-to-wasm/releases/tag/v2026.5-2), upstream Goose v2026.5, and [goose-net v1.8.8](https://github.com/josephheinz/goose-net/tree/v1.8.8).

## Run

From the project root, on Linux x64 with GCC and Python 3 installed:

```bash
bash scripts/install-toolchain.sh
python3 scripts/build-interop.py
make run-interop
```

Open **http://127.0.0.1:5576**. The optional final argument selects another port: `make run-interop -- 5590`. The server expects the project root as its working directory; the npm command sets it correctly. All compiler installations and build caches remain inside the project.

Open **http://127.0.0.1:5576/resume** for the native-rendered counter/list and binary state-resumption test. The [resumption report](../../results/resumption.md) explains the format and proof boundaries.

## Nonblocking native reactor

A separate service implements the next server architecture using libuv, nonblocking inbound and outbound TCP, Goose continuation state, deadlines/cancellation, bounded writes/queues, and a bounded blocking-work adapter. It does not replace this demo's server. See [server-architecture.md](../../docs/design/server-architecture.md) for the design and current HTTP restrictions.

```bash
# From the project root; requires libuv development headers/library and pkg-config:
python3 scripts/build-reactor.py
make run
```

Open `http://127.0.0.1:5575/join` or `/stats`. Run the reactor tests with `npm test -- --reactor-only`. The full `npm test` now includes these checks, so build the reactor before running it. Optional ASan/UBSan validation uses `python3 scripts/build-reactor.py --sanitize`, then `npm test -- --reactor-sanitize`.

Open **http://127.0.0.1:5575/customers** for the [plain-Goose reactive async page](../../docs/design/reactive-slice.md). It uses a shared typed profile/orders resource for native SSR and Wasm interactions, preserves SSR DOM on activation, and handles coherent refresh, error/retry, supersession and disposal. The reactor build now also builds `customer.wasm` and preloads the required assets before accepting connections. Run its tests with `npm test -- --reactive-only`.

Open **http://127.0.0.1:5575/graph-customers** for the [async dependency graph](../../docs/design/async-graph.md). Orders produce a subtotal that starts a quote; a final boundary publishes the complete view. An independent widget demonstrates scope-isolated cancellation. The build also produces `graph.wasm`. Tests: `npm test -- --graph-only`; optional instrumented native server: `npm test -- --graph-sanitize` after a sanitizer build.

Open **http://127.0.0.1:5575/solid** for the [Solid-style language/transpiler prototype](../../docs/design/solid-language-prototype.md). Source is `solid/Counter.gsx`; the [compiler written in Goose](../../packages/compiler/README.md), launched through `scripts/gsxc`, generates signal state, memo dependencies, static component instances, events, SSR and client bindings as ordinary Goose. The reactor build includes this compiler step and produces `solid.wasm`. Tests: `npm test -- --solid-only`; optional native instrumentation: `npm test -- --solid-sanitize` after a sanitizer build.

Open **http://127.0.0.1:5575/solid/examples** for [three runnable translations from Solid 2.0's docs](../reactivity/examples/README.md): shipping estimates, derived cart totals, and live component props. Each uses its own generated Goose model and Wasm page module. Tests: `npm test -- --examples-only`. The [compatibility ledger](../../docs/design/solid-compatibility.md) records the full intended scope and remaining gaps.

The native join demonstration requests the same endpoints from Goose workers:

```bash
build/native-join 5576
```

## Code and responsibilities

| File | Responsibility |
|---|---|
| `app.goose` | Browser application state, UI text, request dispatch, JSON validation, generation checks, and response retention |
| `join.goose` | Explicit two-result join state, shared by native and Wasm builds |
| `server.goose` | Native HTTP server, static files, and delayed response endpoints |
| `native-join.goose` | Two native worker requests and typed message collection |
| `resume_state.goose` | Fixed binary transfer schema shared by native and Wasm compilers |
| `resume_server.goose` | Native HTML rendering and embedded binary snapshot from the same state |
| `resume.goose` | Restore into final Wasm state, validate, and handle subsequent events |
| `resume-fixture.goose` | Native binary producer/consumer for cross-target round-trip tests |
| `public/resume-bridge.js` | Base64 transport decoding, one bulk state copy, and direct event binding |
| `public/bridge.js` | Instantiate Wasm; copy slices across the ABI; expose DOM, clock, fetch, and abort capabilities; forward events to exports |
| `public/vendor/` | Unmodified compiler-project ABI/runtime helpers, with their license |

HTML and CSS provide the page layout. JavaScript supplies browser APIs; it does not implement application state, response parsing, generation filtering, or the join decision. The browser host uses ordinary fetch callbacks and exported Goose functions. It requires neither JSPI, SharedArrayBuffer, nor cross-origin isolation.

## Verify

```bash
python3 scripts/build-reactor.py
npm ci
npx playwright install chromium firefox
npm test
```

The concurrency and resumption suites start and stop their own native servers on ports 5577 and 5578. They cover both Chromium and Firefox, actual server-side request overlap, event state, cancellation, stale/duplicate completions, HTTP errors, malformed JSON, schema mismatch, body-size limits, retained response bytes, temporary-storage reuse, explicit bounds/capacity failures, and binary resumption without initial DOM writes. Tests can reuse Linux browser installations already in the Playwright cache; actual engine versions are recorded. `PROTOTYPE_CHROMIUM_EXECUTABLE` and `PROTOTYPE_FIREFOX_EXECUTABLE` override executable selection.

Current build measurements and versions are written to `build/prototype-build.json` from the repository root. Historical test evidence is retained in `results/prototype-checks.json`. Desktop and mobile screenshots are also saved under `../results/`. Timings are local smoke measurements, not isolated performance benchmarks. Deliberate bounds and capacity tests print expected runtime-error messages.

## What this establishes

Goose source can be compiled locally to browser Wasm and integrated with a native Goose service using an existing independent compiler. Browser and native code can start independent requests, overlap their waiting time, and join typed results. Response buffers survive individual callback invocations, and repeated tested operations reuse linear memory after warming.

The 300 ms and 500 ms endpoints should complete together in roughly 500 ms plus overhead, rather than 800 ms. The tests verify backend start timestamps as well as frontend dispatch overlap. The test server uses six blocking workers, each accepting and handling one connection at a time. Independent poll loops on one listener did not reliably distribute connections, so they are not used by this test server.

## Limits and remaining questions

See the [size analysis](../../results/wasm-size-analysis.md) for measured attribution and smaller experimental builds. The general JSON tree parser is the largest contributor; the analysis does not replace this prototype's binary.

- The join API is a small explicit state machine, not a new Goose `async` feature. Native code uses threads; the browser uses callbacks. This demonstration waits for both operations and records failure; exact Promise.all fail-fast and cancellation semantics remain framework design work.
- The Wasm compiler uses checked fixed data regions within a configured maximum of 16 MiB here. One region can exhaust before the whole memory is used. There is no demonstrated general-purpose relocating allocator. Browser linear memory retains its high-water size; stable repeated runs do not establish freedom from every possible leak.
- An abort is treated as fatal to that instance. The deliberate bounds and capacity tests use separate instances; production recovery would replace a failed instance.
- The full test module is about 127 KB raw and includes JSON parsing and diagnostic exports. It does not establish the original 2–8 KB island target. The build is not minified or size-tuned; gzip sizes in the evidence are estimates, and the demo server currently serves uncompressed files.
- Retained bodies are copied across the JS/Wasm boundary. The resumption test establishes native/Wasm byte agreement only for its versioned integer/fixed-array schema. General binary resumability, variable-size object images, lazy islands, shared module memory, routing, authentication, production scheduling, and a reactive framework remain outside this prototype.
- The browser side has been exercised in Chromium and Firefox, not Safari or mobile hardware. HTTPS, real external API integrations, sustained load, and broad language conformance have not been tested here.
- Caching parameterized requests remains a future feature; this prototype contains no caching or deduplication.
## Scoped region streams

The first component-region runtime is implemented in ordinary Goose: immediate region identities, eager producer registration, typed child streams, bounded output/I/O admission, a shared render deadline and deferred HTML patches. Build with `python3 scripts/build-reactor.py`, run the reactor and open `/regions`. Test with `npm test -- --regions-only`. See [contract and limits](../../docs/design/region-runtime.md). This slice uses explicit producer frames; general async GSX lowering and native HTTP response streaming remain future work.
