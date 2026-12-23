# Owned Goose stream operators: first implementation

Implemented December 6, 2026. This is a general event-stream library in [streams.goose](../../packages/runtime/streams/streams.goose), compiled unchanged to native Goose and browser Wasm. It extends the earlier task experiments with reusable operators; it is not an application-specific fixed graph, a full Rx implementation, or new GSX syntax.

## Run

```bash
python3 scripts/build-reactor.py
make run
```

Open **http://127.0.0.1:5575/streams**. Send A twice, then B once: latest reports `(2, 101)` while zip reports `(1, 101)`. A also flows through a 300 ms debounce and one-second sampling clock. Exceeding four unmatched A values fails the zip branch while latest/debounce/sample continue. Disposal stops timers and rejects subsequent activity.

The runnable [demo.goose](../../packages/runtime/streams/demo.goose) composes the operators; [streams.html](../../examples/interop/public/streams.html) supplies buttons and a plain event log. The demo now shows both `delay` (every input retained) and `debounce` (latest input retained) on the same A source. Application counters, joins, buffering and timing decisions remain Goose. The small [host clock](../../packages/browser/stream-clock.js) supplies one browser wakeup for the earliest Goose deadline, with cancellation/epoch checks. It does not hold stream values or implement operators. This is a client-started runtime demo, not server-rendered stream resumption.

## Composing the library

```goose
import std;
import streams;

fn main() {
    var owner = streams::scope();
    let a = streams::source(owner);
    let b = streams::source(owner);
    let clock = streams::interval(owner, 1000);
    let latest = streams::combine_latest(owner, a, b);
    let paired = streams::zip(owner, a, b, 4);
    let sampled = streams::sample(owner, a, clock);
    let settled = streams::debounce(owner, a, 300);

    assert(streams::listen(owner, latest));
    assert(streams::listen(owner, paired));
    streams::send(owner, a, 1);
    streams::send(owner, a, 2);
    streams::send(owner, b, 10);
    // Drain the scope's observation queue; latest has (2, 10), zip has (1, 10).
    loop {
        let event, ok = streams::take(owner);
        if !ok { break; }
        print(event.value.items[0], ", ", event.value.items[1]);
    }
    streams::dispose(owner);
}
```

Constructors return scope-checked stream handles and register their own dependencies; authors do not assign node IDs, dirty masks or generation counters. This is an ordinary Goose library API, with scope parameters explicit. The eventual compiler can generate registration/ownership from GSX, but that lowering is not implemented. No literal JavaScript Observable or Promise objects are needed.

## Operator contract

All streams are hot, multicast within one scope's operator graph, and preserve repeated equal events. Registration does not replay historical events. `listen` attaches a node to one scope-level observation queue; it is not a separate independently buffered subscription for every call. Build connections before sending initial input. One scope runs on one event-loop thread; worker completions must be posted back to that owner. The current global owner-ID allocator is not a multi-loop/thread-safe allocator.

| API | Output and owned state |
|---|---|
| `source(owner, width=1)` / `send` / `push` | External event input; payloads are copied into owned storage. `send` supplies one integer; `push` supplies a matching tuple. |
| `interval(owner, period, first=0)` | First value after one positive period, then incrementing integers; no initial synchronous emission. |
| `debounce(owner, input, ms)` | Retains latest pending event, resets deadline, emits after quiet. Zero delay waits for a scheduler pump. Completion flushes pending output immediately; errors discard it. |
| `throttle(owner, input, ms)` | Leading-edge bounded throttle: emits the first event in each time window and suppresses later events until the scheduler deadline. Equal events remain distinct across separate windows; completion ends the branch without inventing a trailing event. |
| `delay(owner, input, ms, capacity=8)` | Copies every event into a bounded FIFO and emits each at its due time, preserving arrival order for equal deadlines. Zero delay still waits for `advance`. A smaller capacity is valid; overflow emits a branch error while sibling streams continue. Completion stops admission, preserves pending deadlines and emits `END` after the final due value; errors discard pending values immediately. |
| `sample(owner, values, ticks)` | On a tick, emits the latest value only if a new value arrived since the previous sampled emission. Either input completing ends this operator. |
| `with_latest(owner, trigger, values)` | Only the primary trigger emits, after the auxiliary input has a value; emits the trigger and latest auxiliary values as a tuple. Completed auxiliary values remain usable; an empty completed auxiliary ends the operator. |
| `combine_latest(owner, a, b)` | Waits for both first values, then emits on either input. Completed cached input remains usable; both done, or an empty completed input, ends the operator. |
| `zip(owner, a, b, capacity=8)` | FIFO positional pairing, bounded independently per input. Completes when a completed input's queue is exhausted. Overflow errors this branch; it never drops old values to make room. |
| `switch_latest(owner, input, operation, width=1)` | Issues owned async work commands, cancels the preceding operation, accepts only its current completion. Input completion waits for the final pending operation. |

Combined tuples flatten in input order. The current scalar-oriented payload representation is one to four `i64` fields; this is not arbitrary `Stream<T>` support yet. Stream error/completion events share a channel with next-value events. Existing signal equality suppression does not apply to stream events.

`combine_latest` is not a coherent same-generation UI boundary. It can combine independently arriving values from different requests. Correlating selections/generations and publishing consistent async UI remains the responsibility of the general reactive scheduler, not something to infer from a stream join.

## Scheduling and async work

`advance(owner, monotonic_ms)` processes due timers chronologically and then moves the scope clock to the requested time. Equal-time timers fire in registration order, draining propagation between timers. External sources should synchronize the owner clock before delivering events; virtual tests specify that ordering directly. The browser clock's `run(action)` synchronizes first, invokes the action, then rearms the earliest deadline. Backward times are rejected. Interval catch-up preserves ticks up to the work/queue limits, rather than silently coalescing them.

This library drains its bounded event queue synchronously. It is separate from GSX's [implemented scalar staged-write/microtask scheduling](reactive-scheduling.md); event occurrences must not be silently coalesced like scalar writes. It introduces neither an explicit public `batch` API nor legacy `createResource` authoring semantics.

`switch_latest` produces commands through `take_work`:

- `START`: operation identifier, owned input, and an opaque owner/node/generation token. The adapter starts the requested operation without blocking the owner.
- `CANCEL`: cancel the exact token. Cancellation is best effort; a later completion is still rejected.
- `CANCEL_SCOPE`: cancel every operation for this scope, including superseded work whose cancel command was not yet drained.

Adapters return `complete(owner, token, value, error=0)`. Stale, foreign, duplicate and disposed completions are rejected. A mismatched result shape errors the operator. Operations are host-capability identifiers, not manually assigned graph node IDs. The conformance suite simulates completions entirely in Goose on both targets. A real stream-to-HTTP/database worker adapter and compiler-generated function binding remain follow-up work; the browser demo exercises timers and joins, not live switched HTTP requests.

## Ownership and bounds

Scope disposal invalidates completions, removes timers and pending output, and queues scope-wide work cancellation. The embedding owner must drain cancellation commands before releasing/replacing a scope that has external work. The browser clock independently disarms its host wakeup and rejects stale timer callbacks. Scope teardown is explicit in this library; automatic GSX/dynamic component cleanup is still B007/B008 work.

Current per-scope limits are 32 nodes, 256 pending propagation events, 256 observed outputs and 128 work commands. Zip queues hold up to eight tuples per input, with a configurable smaller capacity. Two-input operators currently require distinct input handles. Stored widths are checked during construction/input/completion; queue, timestamp and token counters have explicit bounds.

An input/branch error terminates affected downstream operators without terminating independent siblings. Scope-wide queue exhaustion, invalid construction or deadline overflow fail the scope closed and request cancellation. Hosts must inspect operation results/the scope error rather than assume every submission succeeded. These fixed capacities are prototype limits, not a final general-purpose backpressure architecture. Copying an active scope or sharing it between threads is not supported.

## Design references

Solid 2.0 remains the behavior/API reference. Its [current `from` API](https://docs.solidjs.com/reference/solid-js/reactivity/from/) connects subscriptions, Observables and async iterables to computations. This library is groundwork for that capability, not a claim of compatible GSX async semantics.

For Wasm ownership, the relevant lesson from [Leptos's lifecycle discussion](https://book.leptos.dev/appendix_life_cycle.html) is that reactive work belongs to an owner that controls cancellation and disposal, rather than assuming a component name defines lifetime. We apply that through scope-owned handles and tested teardown; nested reactive ownership is not yet implemented. No Rust ABI assumptions or reference-counted objects were copied into Goose.

The demo uses one page-level Wasm module. Following [Leptos's size guidance](https://book.leptos.dev/deployment/binary_size.html), size claims use an optimized Wasm build and distinguish raw/compressed delivery: currently **50,141 bytes raw / 22,340 bytes gzip** for the demo, plus the host/vendor JavaScript. The prototype serves the raw module. The conformance module is larger because it contains all test paths; these are not release-size or cross-framework performance claims.

## Verification and next work

```bash
python3 scripts/build-reactor.py
npm test -- --streams-only
# Whole application regression suite:
npm test
```

The focused suite contains **88 checks**: 38 semantic cases on native Goose, the same 38 on Wasm, native/Wasm output parity, warmed-memory reuse, two host-clock checks, and four real-browser checks in each of Chromium/Firefox. Cases include timing boundaries, readiness, positional pairing, repeated equal events, delayed completion, overflow, branch isolation, async cancellation, late/duplicate completion and scope disposal. [Evidence](../../results/streams-checks.json).

The same 26 native cases passed ASan/UBSan with no diagnostics. LeakSanitizer cannot run under this environment's ptrace, so the successful sanitizer run disables leak detection and records the initial limitation explicitly. [Sanitizer evidence](../../results/streams-sanitizer-checks.json).

Remaining B047 work includes map/filter/scan transforms, time/count batches, merge/concat/exhaust async policies, generic payloads, independent sink subscriptions, configurable backpressure, automatic scope cleanup and native reactor/GSX integration. A separate internal libuv wake bridge now has actual native and sanitizer evidence; automatic production-host attachment and GSX wiring remain open. See [native wake bridge](stream-native-wake.md). SSR streaming and resumption of external subscriptions need explicit handoff policy before they can be claimed.
