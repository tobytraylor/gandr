# Plain-Goose reactive async slice

Implemented December 6, 2026. This is the next experiment after the [native reactor](server-architecture.md): one customer-selection page running the same application model on the native server and in browser Wasm. No Gandr syntax, component parser, or JavaScript application model was introduced.

The subsequent [async graph experiment](async-graph.md) adds dependent async work, synchronous derived nodes, a coherent terminal boundary, and independently cancellable scopes on a separate page. This paired-resource page is retained as a regression baseline.

## Run

```bash
python3 scripts/build-reactor.py
make run
```

Open **http://127.0.0.1:5575/customers**. `/customers/2` server-renders the alternate customer. `/customers/3` exercises the initial-load failure path and returns HTTP 502. All network endpoints remain local test fixtures.

```bash
npm test -- --reactive-only
# Existing browser, resumption, reactor, and new reactive checks:
npm test
# Optional: run against the ASan/UBSan-instrumented native server too.
python3 scripts/build-reactor.py --sanitize
npm test -- --reactive-sanitize
```

## The application API

The public model operations are ordinary Goose functions:

```goose
var model = customer::Model {};
customer::select(model, 2);         // Starts profile and orders together.
customer::select(model, 2, true);   // Explicit refresh / retry.
let cents = customer::total(model);
customer::dispose(model);
```

These are actual functions, not proposed syntax. The model has a typed `tasks::Pair<Profile, Orders>`. It supplies two URLs and pure typed decoders to the library. The task library manages generations, completion slots, duplicate/stale rejection, pending state, cancellation, and atomic result commit. Framework adapters forward completion records; page event handlers do not coordinate callbacks or workers.

The implementation is split into:

| Source | Responsibility |
|---|---|
| [tasks.goose](../../examples/legacy/reactive/tasks.goose) | Generic two-source resource, lifecycle, completion routing and coherent commit |
| [customer.goose](../../examples/legacy/reactive/customer.goose) | Shared typed profile/orders model, schema decoders, selection and derived total |
| [customer_server.goose](../../examples/legacy/reactive/customer_server.goose) | Native SSR adapter, controlled backend endpoints, startup-only asset loading |
| [client.goose](../../examples/legacy/reactive/client.goose) | Wasm entry points, state resumption and explicit view bindings |
| [customer-bridge.js](../../packages/browser/customer-bridge.js) | Browser fetch/abort, bounded byte reads, memory/DOM capabilities and event binding |

Native transport remains C/libuv. JavaScript provides browser capabilities. JSON parsing, validation, selected/committed state, joins, totals, and UI state decisions are Goose on both targets. There is no framework transpiler.

## Resource semantics

- Selection changes start independent profile and order requests immediately. Selecting an already selected loaded/pending customer does not reload it; explicit refresh does.
- While refreshing, the last successful profile, order count and total remain visible. The requested selection and pending status can change before committed data does.
- A partial successful completion does not update either committed value. Both results must succeed before the pair changes, so a new profile cannot appear with another customer's order total.
- This slice uses **collect-all**, not Promise.all fail-fast: a failed operation is recorded and the refresh settles after both operations finish. Failure retains the last successful pair. The UI exposes an error and a retry action.
- A new selection invalidates the previous generation before cancelling its host operations. Late results are ignored even when cancellation is not honored.
- Disposal invalidates the resource, cancels outstanding work and prevents subsequent loads or commits. The remove-component action disposes before removing its DOM and detaches its browser listeners. Page exit also disposes it.

Amounts are integer cents. Profiles have a 32-byte UTF-8 name capacity, orders have four amount slots, and each amount is bounded to avoid overflow in the total. These are deliberately small fixture schemas, not general commerce models.

The total is a pure derived function of committed orders, recomputed when updating the view. It is not yet a dependency-tracked memo. Selection invalidation is an explicit model function rather than a general signal graph.

## Native rendering and Wasm resumption

For `/customers`, the native request creates a model and starts the same paired resource used by the browser. Backend endpoints use reactor timers, so waiting does not occupy the loop. Two actual outbound HTTP requests complete independently; the shared Goose decoders and resource commit determine the initial view. SSR waits for the whole pair; this slice does not stream HTML.

Native Goose renders the completed model and embeds a versioned **92-byte** fixed-layout snapshot in the HTML. It contains selected customer, profile and orders. Browser code base64-decodes the image and copies it into a bounded Wasm snapshot object. Goose validates the image and seeds the typed resource with completed values. No initial data fetch, HTML rendering, or initial view writes occur during ordinary activation.

Unlike the earlier direct-final-storage resumption experiment, this resource has runtime metadata outside the wire image. Restoration includes typed assignments from the transfer object into the resource's values. This is not a claim of one copy end to end or raw relocation of a live async graph. No pending native operation is transferred.

Bindings retain existing DOM nodes and preserve text/input/focus during ordinary activation. If a user changes the dropdown before the module is ready, binding applies that user intent afterward as a new selection. The prototype uses explicit IDs and event exports; a compiler has not generated these bindings.

## Bounds and transport changes

The reactor now serves preloaded HTML, JavaScript, CSS and Wasm with explicit content types. Assets are read before accepting requests, avoiding synchronous file reads during request handling. The bounded transport body limit increased from 64 KiB to **256 KiB** to carry the page's Wasm file; queue/output byte budgets remain 16 MiB. The browser incrementally reads each data response with a 16 KiB limit, and the task library checks that limit before decoding too.

The native HTTP adapter remains the restricted loopback GET implementation described in the server specification. Browser requests can be aborted through AbortController. This slice does not yet provide a cross-target timeout API; native requests have reactor deadlines, while browser fetch has no separate framework deadline.

## Validation and size

[reactive-checks.json](../../results/reactive-checks.json) records native SSR, direct Wasm tests, Chromium and Firefox versions, bytes, hashes, and browser lifecycle checks. Tests cover reverse completion order, stale/duplicate results, ignored cancellation, error/retry/recovery, malformed and mismatched payloads, capacity/amount limits, invalid snapshots, bounded response reads, warmed memory reuse, preserved SSR DOM, pre-activation selection changes, and disposal with pending work. The native sanitizer run records separate evidence in `results/reactive-sanitizer-checks.json`.

All **36 new checks** pass in addition to the **78 existing checks**, for **114 checks across the suites**. Native initial loading of the two 300/500 ms sources took about 505 ms in a recorded ordinary run. These are local correctness/smoke measurements, not a benchmark against another framework.

The first working page compiled to **134,397 bytes raw / 45,338 bytes gzip** of Wasm. This includes the general JSON parser and diagnostic exports; it is not a minimized delivery build, and the demo serves it uncompressed. The snapshot is 92 bytes before base64. Total delivery also includes the bridge and vendor ABI helpers. The result continues to support page-level splitting as the initial direction, rather than assuming tiny standalone islands.

## What this does not establish

This is a bounded reusable paired resource, not full Solid 2.0 parity or a general async computation graph. It currently assumes one resource context per Wasm instance/native request: host cancellation is scoped to that context. Multiple independently disposed resources in one page module need explicit resource/scope IDs. Arbitrary component/list lifetimes, automatic DOM-removal detection outside the framework action, runtime subscriptions, optimistic actions, streaming boundaries, and state restoration during pending work remain unimplemented.

**Confirmed direction:** Solid 2.0 is the async behavioral reference, even though Svelte 5 supports many comparable capabilities. This pair experiment is a stepping stone toward composable async computations and downstream derivations, coherent refresh, pending/error boundaries, and scoped disposal. Its explicit collect-all pair is not the final async model. Template syntax remains a separate, deferred decision.

The HTML rendering and client bindings are hand-authored. This experiment makes the semantics concrete before choosing JSX-like versus template syntax; it does not settle that choice. Parameter-keyed caching remains deferred.

Next, use this working slice to review authoring ergonomics and specify the smallest scope/task API that supports multiple resources. Then compare component-format examples against the same behavior. Production HTTP parsing and keep-alive, real database adapters, streaming backpressure, and operational validation remain separate work in the native server plan.
