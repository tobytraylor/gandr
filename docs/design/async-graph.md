# Plain-Goose async graph: next behavioral slice

Implemented December 6, 2026. Solid 2.0 remains the async behavioral reference; component syntax remains undecided. This extends the earlier [paired-resource experiment](reactive-slice.md) with a real dependency scheduler and isolated resource scopes. The earlier page is preserved as a regression baseline.

**Architecture clarification:** Toby emphasized that customer-specific graphs are validation fixtures, not the intended framework abstraction. Stop expanding application-specific graphs as the main development direction. The framework needs a general async runtime and reactive scheduler; the eventual DSL should let authors express ordinary Solid 2.0-style computations and generate the dependency/continuation wiring. Authors should not declare node IDs, masks, dispatch switches, or fixed graphs. The eight-node prototype validates behavior but does not define the production graph representation or authoring API. Further runtime work should be evaluated with varied small conformance cases rather than more customer-specific infrastructure.

## Run

```bash
python3 scripts/build-reactor.py
make run
```

Open **http://127.0.0.1:5575/graph-customers**. The paired-resource baseline remains at `/customers`.

```bash
npm test -- --graph-only
# All existing and graph suites:
npm test
# Optional native memory/undefined-behavior instrumentation:
python3 scripts/build-reactor.py --sanitize
npm test -- --graph-sanitize
```

## The graph being exercised

```mermaid
flowchart LR
    S[Selected customer] --> P[Async profile]
    S --> O[Async orders]
    O --> T[Derived subtotal]
    T --> Q[Async quote]
    S --> Q
    T --> G[Derived grand total]
    Q --> G
    P --> V[Coherent display boundary]
    O --> V
    G --> V
    B[Independent background resource] --> W[Separate widget]
```

Profile and orders start together. Once orders complete, a synchronous derived node computes the subtotal; that makes the quote node runnable. The quote URL includes the selected ID and the actual derived subtotal. A second synchronous node computes the grand total. The final boundary waits for profile, orders and grand total, then publishes the complete typed view.

The scheduler advances these dependencies; the completion adapter does not manually start the next request. The quote can start and finish while profile is still pending. This is a meaningful difference from joining two requests and starting everything else after that join.

## Library and application responsibilities

[graph.goose](../../examples/legacy/reactive/graph.goose) is a reusable bounded scheduler. It provides graph definition, invalidation epochs, ready-node discovery, async dispatch, completion acceptance, dependency failure propagation, settlement, and disposal. Payloads remain typed through `Value<T>` in the application model. Evaluation and decoding functions are static Goose function parameters, not escaping runtime closures.

[customer_graph.goose](../../examples/legacy/reactive/customer_graph.goose) declares the dependency edges and typed computations. [graph_client.goose](../../examples/legacy/reactive/graph_client.goose) supplies explicit view bindings, and [graph_server.goose](../../examples/legacy/reactive/graph_server.goose) runs the same model for native SSR. [graph-bridge.js](../../packages/browser/graph-bridge.js) supplies browser capabilities and scoped AbortControllers. Native C/libuv supplies nonblocking HTTP and scope-filtered cancellation.

Dependencies are currently **explicitly declared**, and the application evaluator dispatches typed node computations by node ID. There is no automatic read tracking, general memo API, Gandr parser, or compiler-generated graph yet. This is a scheduler/semantics experiment, not the final authoring surface. Pure derived values execute synchronously when their dependencies become ready; async nodes request work through the host adapter.

## State and commit rules

Each node is blocked, running, ready, failed, or skipped. A node becomes runnable when all its declared dependencies are ready in the current epoch. Descendants of failed nodes are skipped, so invalid inputs do not start dependent requests. Other independent work can finish. The graph settles once every node is terminal; this is an explicit collect-settled policy, not a promise of exact Solid boundary scheduling.

Candidate payloads stay separate from the published `View`. A refresh retains the last completed view while candidates advance. Only the terminal display boundary publishes a new profile/subtotal/quote/grand-total combination. Errors retain the previous view. A subsequent selection or retry clears errors and starts a fresh epoch, allowing the graph to recover.

Completions must match scope, epoch and a currently running asynchronous node. Stale, duplicate, wrong-scope and synchronous-node completions cannot mutate the graph. Invalidating before cancellation protects against late results even when an adapter ignores AbortSignal. The quote decoder also checks that the response's customer and subtotal match its upstream inputs.

## Independent scopes

The customer graph uses scope 1. A second widget uses scope 2 and performs its own delayed HTTP read. Starting, refreshing or disposing either graph cancels only operations in that scope. Disposing one widget detaches its event handlers and removes only its DOM. Page exit disposes both. Closing a native request still cancels all work belonging to that request, across scopes.

Scope IDs are currently assigned explicitly and must be unique within a Wasm instance or native request. They range from 1 to 15. Epochs are bounded at one million to fit the native token encoding safely; they do not wrap into old identities. This is not yet a dynamic component-scope allocator or parent/child scope tree.

The native `/graph-scope-dispose` check starts both graphs inside one HTTP request, disposes the customer graph, and verifies that the background read completes successfully. Browser tests check the same property with real fetches, plus the inverse disposal direction in controlled Wasm tests.

## Native rendering and resumption

Native SSR runs the graph, including the dependent quote and independent widget, before returning the page. The controlled profile/order endpoints wait 300/500 ms via reactor timers; quote waits another 80 ms after orders; the sibling widget waits 400 ms independently. A recorded local SSR run finished in about 599 ms, consistent with overlapping independent work. This is a local smoke measurement, not a throughput benchmark.

The HTML embeds a versioned **136-byte** fixed-layout snapshot of the completed boundary and sibling value. Wasm validates that profile/order identities, subtotal, quote inputs, fee and grand total agree. Activation seeds completed values without re-evaluating the graph, refetching data, rebuilding the DOM, or changing the initial view. The dependency definition is established from Goose code on the first later invalidation; no live native task or socket is relocated.

Tests preserve existing DOM node identity, input and focus across activation. As before, the bridge makes one JS-to-Wasm snapshot copy followed by typed restoration; this is not zero-copy end to end or a general serialized reactive graph.

## Bounds and remaining limitations

- Up to eight explicitly wired nodes per graph. Edges can point only to earlier declared nodes, preventing cycles and unknown references.
- Up to fifteen explicitly assigned scopes per context; no automatic scope allocation, reuse or dynamic dependency rewiring.
- Existing transport limits still apply, including four attached operations per native request. A larger fan-out can fail admission with 503; the graph does not currently queue beyond that limit.
- Browser response reads and graph decoding are bounded to 16 KiB. Fixed profile/order capacities remain unchanged.
- The display boundary is currently a hand-authored terminal node, not a general nested boundary system. Changes invalidate the whole graph; selective invalidation, shared subgraphs and memoized unchanged nodes are not implemented.
- Errors, pending state and disposal are represented by the library, but automatic error-boundary placement, reveal ordering, optimistic actions, async iterators, streaming SSR and browser task deadlines remain work.
- The legacy paired-resource page still uses its original single cancellation context; it is not mixed into a multi-scope instance.

## Validation and size

[graph-checks.json](../../results/graph-checks.json) records source/binary hashes, native SSR, controlled Wasm completions, Chromium/Firefox checks, dependency order, failure skips, recovery, stale results, scope isolation, validated snapshots, cleanup and warmed memory reuse. A separate sanitizer run records `results/graph-sanitizer-checks.json`.

All 26 graph checks and the 114 existing checks pass: **140 checks in the full suite**.

The first graph page module is **146,975 bytes raw / 48,761 bytes gzip** with JSON and diagnostic exports. The server currently serves it uncompressed. This remains a separate page module, not independent Wasm islands. The screenshot is [async-graph.png](../../results/async-graph.png).

## Next design questions

This establishes explicit async graph execution on native and Wasm targets. The next step is the general runtime/compiler contract: typed task completion, continuation scheduling, ownership and disposal, reactive invalidation, and coherent boundary commits. Validate that contract across independent, dependent, conditional and disposed computations. The eventual DSL generates the wiring; hand-wired fixtures are not an API to polish or expose to application authors. Component markup remains a later decision.
