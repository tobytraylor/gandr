# Native async server: specification and first implementation

December 6, 2026. Companion to [design-and-plan.md](design-and-plan.md).

## Goal and scope

A small number of event-loop threads must progress hundreds or thousands of concurrent waiting requests. Waiting for sockets, timers, a database connection, or a backend result must not occupy an event-loop thread. CPU work and blocking drivers need explicit isolation and bounded admission.

The first implementation is a real native Goose service with a libuv C capability layer, nonblocking inbound and outbound TCP, timers, request deadlines, cancellation, bounded completion queues, and an adapter for blocking work. It is independently runnable alongside the existing browser/resumption demo. It is not a complete production HTTP server or the final application-facing async API.

gweb's per-worker poll loops multiplex inbound reads but execute application handlers synchronously. Its worker architecture can serve production workloads with appropriate capacity planning; it does not supply the desired yielding task execution. Blocking worker architectures are not inherently invalid. Our requirement is specifically to avoid tying up reactor threads while requests wait, and to make concurrency straightforward for Goose application code.

## Execution model

Use **libuv** as the initial reactor foundation. Its network sockets are nonblocking and use epoll on Linux, kqueue on applicable BSD/macOS systems, and IOCP on Windows. One loop belongs to one thread; multiple loops can run on different threads. See the [libuv design](https://docs.libuv.org/en/v1.x/design.html). We have built and tested only Linux here; choosing libuv does not itself validate the Goose application on other platforms.

The first service runs one event loop. This deliberately tests high concurrency without adding network worker threads. The process has Goose runtime threads in addition to the loop; the test measures its baseline rather than asserting that the entire process has one thread. Later, shard across a configurable number of loop threads, with each connection and its request frames owned by exactly one loop. Cross-loop messages must be copied or transferred explicitly and wake the destination loop; a connection's handles must not be accessed concurrently.

The C layer performs transport operations and queues completion records. Goose pulls a record, updates typed application state, starts further operations or replies, and returns promptly. C never calls back into Goose. This avoids holding a suspended Goose call stack or introducing reentrant execution. After at most 64 delivered records, the pump polls libuv without waiting before delivering more, so queued application events do not indefinitely starve network progress.

Blocking in the kernel poller when no work is ready is expected. Blocking while executing a particular application's database call, synchronous HTTP call, or sleep on the loop thread is prohibited by the runtime contract. Application continuations must also avoid long CPU computations; the current implementation cannot preempt arbitrary Goose code that violates this contract.

## Responsibilities and API boundary

| Layer | Responsibility |
|---|---|
| Goose application | Routes, typed request frames, independent task dispatch, joins, errors, response decisions |
| C support layer | libuv handles, socket buffers, timers, write ownership, completion queue, operation cancellation, bounded work submission |
| Future framework packages/compiler/API | Lower author-facing tasks/await/async derivations to typed continuations; generate disposal and result routing |

Current low-level capabilities are `r_timer`, `r_get`, `r_work`, and `r_reply`; events are request, task completion, and request closure. Requests have monotonic IDs. Task tokens select a continuation within that request. These are implementation primitives, not the final ergonomic API.

Goose frames are stored in a bounded table and checked against the full ID before use. The transport also checks the full ID before resolving a completion. Reusing a table slot must never allow an obsolete completion to mutate a new request. A first-response decision cancels remaining operations; already-queued events for a closed or replying request are discarded.

The C support layer copies bytes it needs to retain. It holds no references to temporary Goose slices after an FFI call returns. Goose copies event payloads into its own temporary storage before processing them. This first runtime uses bounded C heap allocations for transport state; it does not promise a heap-free server. Request arenas or pools can replace those allocations after profiling and lifetime validation.

December 8 keyed-demo asset support: ordinary responses, backend bodies and queued event payloads retain their 256 KiB limit. `application/wasm` responses have a separate 1 MiB cap, checked both at the typed reply entry point and before response allocation. December 9 history publication adds a separate 1 MiB HTML document cap: retaining 22 runs pushed the benchmark history above 256 KiB. The site shell sends a short 500 response if its typed reply is rejected, rather than leaving the request to expire. All responses still share the 16 MiB aggregate output bound and existing absolute request/write deadline. The keyed HTTP/browser tests exercise a Wasm asset above 256 KiB; the site tests cover the larger benchmark history and every retained download. Bounded history pagination remains future work.

## Backend I/O and database connections

There are two distinct adapter paths:

1. **Readiness-driven adapters.** Start a nonblocking operation, retain bounded state, register socket readiness/deadline interests, and deliver a completion when done. The implemented HTTP test adapter exercises actual outbound socket connect/write/read without occupying a worker thread while waiting.
2. **Blocking adapters.** Submit a copied work item to a bounded worker pool. The reactor receives the result later. The current adapter uses libuv work scheduling; its [thread-pool documentation](https://docs.libuv.org/en/v1.x/threadpool.html) describes worker execution and completion on the loop. The test fixes the pool to four threads and permits at most 16 outstanding jobs, including queued jobs. Excess submissions immediately fail with a capacity result, mapped to HTTP 503 by this example.

A database connection pool must have a separate bound on connections and a bounded, cancellable acquisition queue. Waiting for a connection must suspend the task rather than block the reactor. A synchronous database driver can be used on the worker path; a database's network connection and query are still resource limits even with asynchronous execution. Different adapters may need separate pools to prevent a slow workload from starving unrelated work. No database driver is implemented yet: `/blocking` sleeps in the worker pool to test the isolation boundary.

Cancelling queued work should prevent it from starting where supported. Running blocking work may not be interruptible. In that case it retains its own copied storage until completion and its obsolete result is discarded. Releasing the HTTP request must not free memory a worker still uses. CPU-heavy work follows the same offload/admission rule; a worker pool is not permission to create unlimited threads.

## Request and operation lifetimes

- Accept only within the configured connection capacity. Unused speculative browser connections have a separate 10-second idle limit and close silently. Arm the absolute request deadline on the first received byte, including time spent receiving headers; later bytes do not restart it.
- Deliver a request only after framing has been checked. Its continuation can start multiple independent operations before returning to the pump.
- For each operation, retain only owned bytes and its request ID/token. Apply operation and request limits before allocation/submission.
- A disconnect, timeout, response decision, or shutdown cancels outstanding request operations. Close handles asynchronously and free their storage only when libuv's completion/close callbacks permit it.
- A deadline returns 504 when a response can still be sent. A small, bounded flush window avoids waiting indefinitely on a stalled peer.
- On normal response completion, send FIN and briefly drain unread input before final close. This prevents an immediate reset from hiding an error response when rejected input remains unread.
- SIGTERM/SIGINT stop acceptance, cancel active requests, drain outstanding close/work callbacks, and require `uv_loop_close` to succeed. This is orderly cancellation, not yet a configurable graceful-request-drain policy.

## Bounds and backpressure

Implemented defaults are intentionally explicit:

| Resource | First implementation |
|---|---:|
| Connections/request slots | 8,192 maximum; lower capacity selectable at startup |
| Outstanding operations | 8,192 globally; at most 32 attached to one request (raised for async component fan-out plus deadline timers; global cap unchanged) |
| Request header bytes | 8,192 |
| Response body bytes | 262,144 (raised to serve the reactive page Wasm) |
| Backend response bytes | Header limit plus body limit |
| Queued event records | 32,768 |
| Queued event payload bytes | 16 MiB |
| Outstanding response write bytes | 16 MiB globally |
| Blocking jobs, queued plus running | 16 |
| Absolute request deadline | 1,500 ms from the first request byte in the example |
| Idle connection limit | 10,000 ms before any request bytes; silent close |

Timers use reactor handles, not sleeping threads. Writes retain owned buffers until asynchronous write/close completion. The current service sends one bounded response per request. A global byte-budget failure closes the connection; a task-admission failure is surfaced to Goose. Full connection capacity accepts/closes excess sockets without allocating application frames, so clients may see a reset/EOF rather than HTTP 503. These are testable overload policies, not silent unlimited queues.

The bounded chunked transport now supplies this first streaming slice: `r_stream_begin/write/end` retain one owned write per connection, return a busy result until the drain wake, and let producers retry a retained packet; disconnect and cancellation release the pending write and owned operations. See [native streaming transport](native-streaming-transport.md) and [compiler output streams](compiler-output-streams.md). Slow consumers still must not cause unbounded buffering or monopolize the loop. The existing delayed-reader checks prove bounded writes and independent progress, not sustained adversarial fairness or tail-latency behavior across mixed slow and busy clients.

## HTTP scope and production requirements

The first inbound transport accepts HTTP/1.0 or HTTP/1.1 GET requests and a bounded scalar RPC-only POST extension. Ordinary paths have no request body; `/_gsx/rpc/` requires a bounded Content-Length body and explicit loopback RPC headers/origin policy. Transfer encoding, pipelining and connection reuse remain unsupported. See [server-function transport](server-functions.md). It closes after each response. The outbound test adapter targets numeric loopback IPv4 and understands bounded Content-Length or connection-delimited responses; it rejects transfer encodings. It is sufficient for the controlled fan-out experiment, not arbitrary internet HTTP.

Before production use:

- Replace the restricted handwritten framing code with a maintained HTTP parser and test fragmented headers/bodies, conflicting framing, keep-alive, methods, uploads, and malformed inputs comprehensively.
- Add keep-alive with per-connection request sequencing and explicit limits; decide HTTP/2 support at the reverse proxy versus application boundary.
- Use a documented TLS/reverse-proxy arrangement, trusted forwarding rules, and production bind configuration. This service binds only loopback and does not implement TLS.
- Add a general outbound HTTP client with async DNS, TLS, chunked responses, pooling, and cancellation, plus real database adapters and bounded connection acquisition.
- Add scheduler fairness instrumentation, mixed slow-reader/busy-owner tail-latency evidence, per-request CPU budgets where enforceable, and error containment. The bounded streaming producer backpressure slice is implemented; broader streaming boundaries remain separate work.
- Add multi-loop sharding, configurable graceful draining, operational metrics, sustained load/soak testing, memory measurements, parser fuzzing, and deployment/resource limits.

The target architecture includes those capabilities; implementing the first reactor does not establish production readiness or full reactive-framework semantics.

## Demonstration routes

| Route | Purpose |
|---|---|
| `/health` | Immediate response while other requests wait |
| `/stats` | Active/peak connections, operation/job counts, admission, cancellation and queue counters |
| `/join` | Concurrent HTTP reads of `/source/a` and `/source/b`, joined by Goose into total 42 |
| `/source/a`, `/source/b` | Reactor timers of 300/500 ms followed by integer responses |
| `/join-fail` | One backend returns HTTP 500; Goose joins to HTTP 502 |
| `/join-timeout` | One backend outlasts the request deadline; cancellation and HTTP 504 |
| `/blocking` | Simulated 300 ms blocking driver on the bounded worker pool |
| `/large` | A 60,000-byte response through asynchronous write ownership |
| `/customers`, `/customers/2` | Shared Goose async model, native SSR and Wasm resumption; see [reactive slice](reactive-slice.md) |
| `/graph-customers` | Explicit async DAG with a dependent quote request and independent scopes; see [async graph](async-graph.md) |
| `/solid` | Generated Solid-style GSX components, signals/memos, native SSR and Wasm resumption; see [language prototype](solid-language-prototype.md) |

The upstream endpoints run on the same reactor, so the fan-out test exercises both incoming and outgoing nonblocking sockets and thousands of waiting request frames. It demonstrates scheduling and ownership, not database throughput or WAN performance. Backend delays are reactor timers, not sleeps on the loop.

## Build and validation

Linux prerequisites: the pinned native Goose compiler, GCC, Python 3, pkg-config, and libuv development headers/library. libuv 1.48.0 is installed on the current machine.

```bash
python3 scripts/build-reactor.py
make run
# Or, from the project root:
build/reactor 5575
```

The optional second executable argument lowers connection capacity. Tests spawn their own processes and ports:

```bash
npm test -- --reactor-only
# All browser, resumption, and reactor checks:
npm test
# Optional native lifetime/undefined-behavior instrumentation:
python3 scripts/build-reactor.py --sanitize
npm test -- --reactor-sanitize
```

The integration test exercises 1,000 simultaneous joins (2,000 backend HTTP operations), responsiveness while waiting, no increase in process threads during network fan-out, quiescent cleanup, backend failures, deadlines, disconnect cancellation, bounded blocking jobs, late worker completion, framing rejection, partial requests, delayed readers, table-slot reuse, connection admission, and shutdown. Evidence is written to [reactor-checks.json](../../results/reactor-checks.json) after a successful run. These are local regression/load checks rather than an isolated capacity benchmark.

The [validation report](../../results/reactor.md) records the original 28 reactor checks, observed local timings, and separate ASan/UBSan evidence. December 8 adds two browser-preconnection regressions, bringing the current reactor suite to 30 checks; idle expiry is silent and request deadlines start at the first byte. `/stats` reports `idle_timeouts` separately from active request `timeouts`. The original checks plus the original browser/resumption tests totaled 78; the new [reactive slice](reactive-slice.md) adds its own suite.

Sources: the reusable [C transport](../../packages/server/transport.c), generic [server application](../../packages/server/application.goose), website-owned [Goose composition](../../website/host/reactor.goose), [root compatibility wrapper](../../scripts/build-reactor.py), and [integration checks](../../tests/reactor.py). The root wrapper delegates site assembly to `website/build.py`; `build/reactor` remains the generated runtime binary.

## Next implementation increments

1. Keep the tested reactor/ownership contract while adopting a maintained HTTP parser and keep-alive.
2. Wrap the explicit Goose request state machine in a typed start/join API; define collect-all versus fail-fast separately from the transport.
3. Integrate a real async HTTP/database adapter and test connection-pool saturation and cancellation.
4. Add streamed UI boundaries with producer backpressure and request disposal.
5. Introduce per-loop sharding and operational validation after single-loop correctness is established.

The slow Reveal examples use explicit `r_request_timeout(id, 15000)` and
`r_get_timeout(..., 15000)` host budgets. Request overrides are accepted only
for a live dispatched request that is not replying (1–60000 ms). Original
`r_get` and other routes retain the configured reactor deadline (1500 ms in
the development server). These prototype controls do not imply production
HTTP configuration or streaming support.


December 19 website graphics integration adds a separate **2 MiB JavaScript
response** cap for correctly typed browser modules, alongside the existing
1 MiB Wasm/image/HTML caps and 256 KiB ordinary response cap. It does not raise
request/RPC/body or the 16 MiB aggregate output bound. The graphics HTTP proof
checks exact bytes and JavaScript MIME for Three.js core (1,403,455 bytes);
see [website animation evidence](website-animations.md#local-implementation-and-evidence).
