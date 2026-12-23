# General typed tasks: B003 runtime contract

Implemented December 6, 2026. [async_tasks.goose](../../packages/runtime/tasks/async_tasks.goose) provides reusable task ownership, typed results, joins, deadlines and cancellation in ordinary Goose, on native and Wasm. This replaces the need to design another application-specific pair/graph abstraction; existing experiments remain regression fixtures.

The API is runtime machinery for the next compiler step, **not GSX async lowering or a new `createResource` API**. The intended authoring surface remains ordinary async reactive computations. Applications/compiler output use typed task handles and stores; host adapters route opaque tokens and commands without application-authored node IDs, generation counters or workers.

December 9 update: [B004's first scalar function compiler](async-compiler.md) now generates owned frames using this API. `deferred(scope, store, timeout_ms)` supplies a typed pending result for an internal computation without emitting a host START command; it retains normal ownership, deadline, resolve/read and release checks. The existing start/join defaults are unchanged. A separate [async signal/component bridge](async-signals.md) now connects these frames to one scalar root owner; dynamic ownership, UI boundaries and local typed recovery remain pending.

## Start and join

The [shared example model](../../packages/runtime/tasks/job_model.goose) starts two operations before waiting:

```goose
var owner = async_tasks::scope();
var records = async_tasks::store(owner, Record {});
var numbers = async_tasks::store(owner, 0 as i64);

let first = async_tasks::start(owner, records,
    async_tasks::request(1, "/source/a"));
let second = async_tasks::start(owner, numbers,
    async_tasks::request(1, "/source/b"));
let joined = async_tasks::all(owner, first, second);
```

Here `Record` is the owned fixed record type from the shared model, and operation 1 is the demo adapter's HTTP GET capability. Starting immediately enqueues a command. The adapter drains both starts without waiting for the first result. There is no implicit sequential execution in `all`; already-started handles can also be shared by several joins.

`read(owner, records, numbers, joined)` returns `Joined<Record, i64>` with the join status/error and typed child outcomes. Use the joined status to decide whether a combined result is ready. Each child can independently settle before the join. This is task readiness, separate from committing reactive values to views.

For a homogeneous array, `all_many(owner, tasks, options)` accepts up to 16 typed handles, including an empty array, and returns an ordered batch. Empty joins succeed immediately. Duplicate task handles preserve duplicate positions without dispatching the same work twice. The lower-level metadata join accepts arbitrary combinations of up to 16 existing task/join tickets; the typed convenience layer currently offers heterogeneous pairs and homogeneous batches, not arbitrary heterogeneous tuples.

## Result and ownership model

- `Task<T>` is a copyable opaque ticket; `Store<T>` owns fixed result cells. Copying a task does not copy or fork its pending result.
- Different stores/types share one scheduling scope. Compile-time checking rejects reading a boolean task through an integer store; runtime identity also rejects the wrong same-type store.
- `Outcome<T>` carries status, a structured `Error`, and a value of type `T`. While not successful, its value is the construction seed, never an uninitialized or previous task's value. Callers must inspect status; GSX suspension/read behavior is B004 work.
- Successful results are copied into typed storage. Reading returns owned values respecting Goose's normal ownership/lifetime rules. The exercised payloads include integers, booleans and fixed records/arrays; this is not a deep-cloning facility for arbitrary borrowed slices or foreign pointers.
- `resolve` accepts a correctly typed value; `decode` runs a compile-time Goose decoder and publishes only if it succeeds. A failed decoder cannot leave a partial result in the store.
- The error type is a fixed structured record with category, code and originating token. Categories include application, transport, decoding, deadline, cancellation, capacity, invalid identity and disposal. Generic domain-specific error payload types are not implemented.
- Joins pin their referenced task slots. Releasing a result while a live join references it is rejected, even after completion; release the join first. Release permits bounded cell reuse with a fresh generation. Old/duplicate/foreign completions cannot overwrite the new result.
- Scope disposal invalidates outstanding tasks before issuing host cancellation. Copy a successful outcome before disposal if it must outlive its owner. Do not independently duplicate live scopes/stores, share them between threads or overwrite them while host cancellation commands remain undrained. Explicit frame factories may transfer their owned values into the final model before host dispatch.

This follows the relevant [Leptos ownership lesson](https://book.leptos.dev/appendix_life_cycle.html): reactive/task identity is a handle, while an owner controls work and data lifetime. The implementation remains Goose-specific; no native/Wasm layout compatibility for arbitrary task objects is assumed.

## Join, error and cancellation policy

`Options { mode: FAIL_FAST, cancel_remaining: false, timeout_ms: -1 }` is the default. Like [Promise.all](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Promise/all), the join becomes successful only after every child succeeds, retains input order, and fails as soon as a child failure is observed. The tasks themselves are independently started. The core does not introduce JavaScript Promise objects or adopt their exact callback scheduling.

Default failure does **not** cancel siblings, so shared tasks can continue for another consumer. `cancel_remaining: true` explicitly cancels referenced pending siblings when a fail-fast join fails, expires or is cancelled. `ALL_SETTLED` waits for all child terminal outcomes and succeeds with their separate typed success/error/cancellation states. The real HTTP example opts into sibling cancellation for its owned work.

Cancelling an undelivered task suppresses its queued start; no host operation needs cancellation. Once dispatched, cancellation sends its exact opaque token. A join's cancellation follows its explicit ownership option. Scope disposal emits a scope-wide cancellation command, covering issued operations even when older individual cancellation commands were not drained. Adapters may ignore an abort or deliver late: token/state checks still prevent publication.

`release` is reclamation, not cancellation: a pending task/group cannot be released. Cancel first, drain any host commands, then release when references permit it. Slot generations never wrap into old identities; exhausted identities stop being allocated.

## Clock and host contract

Every scope runs on one owning event-loop thread. `advance(owner, monotonic_ms)` processes task and join deadlines chronologically. Relative timeouts become absolute deadlines at start/join time. Backward clocks, invalid durations and overflowing deadlines are rejected. A zero timeout expires before dispatch. At an exact deadline, the deadline wins: adapters advance the owner clock before delivering completions.

`deadline(owner)` supplies the next timer wakeup. `take_work` yields:

| Command | Adapter responsibility |
|---|---|
| `START` | Start an operation from the copied request and opaque ticket, without blocking the loop. |
| `CANCEL` | Best-effort cancellation of that exact ticket, safely ignoring already-finished work. |
| `CANCEL_SCOPE` | Cancel all work for the owner, including superseded/queued-cancel operations. |
| `CONTINUE` | In matched compiler-yielding profiles, schedule a checked later-turn CPU continuation; this is not an HTTP start. |

The host returns results to typed storage using `resolve`, `reject` or `decode`. Request descriptors own up to 256 bytes plus an operation identifier and integer key; adapters must copy any retained FFI data during the call. Success/error storage and join decisions remain Goose.

The [browser adapter](../../packages/browser/task-bridge.js) supplies fetch, AbortController, bounded response copying, the existing single-wakeup [clock capability](../../packages/browser/stream-clock.js), and the standalone async compiler's owner-checked later-turn `CONTINUE` callback. It stores controllers/timing diagnostics, not typed application results. The compiled-async native adapter drives the same model through libuv reactor GET/timer capabilities, including a private zero-delay continuation timer. Two small C capabilities, monotonic `r_now` and per-operation `r_cancel`, extend the existing transport. Decoders, group state and decisions remain Goose. No worker thread is occupied while network tasks wait.

Scope/task/store identity and generation are carried separately through browser callbacks. The native adapter maps them to checked, nonreused transport tags instead of truncating/packing identities into an unsafe integer token. Completion bodies are bounded to 16 KiB in the example adapters before decoding.

## Bounds and integration limits

Current scope capacities are 32 tasks/joins, 16 children per join and 64 queued host commands. Each `Store<T>` has 32 typed cells, addressed only after owner/store/generation checks. Admission failures leave existing tasks intact. If cancellation cannot be queued under pressure, the scope fails closed and emits one scope-wide cancellation command rather than leaking already-issued work.

The [bounded admission proof](task-admission-bounds.md) runs the same source
natively and in Wasm: 31-level joins settle in both allocation orders, the
33rd admission returns `CAPACITY` while existing work can still complete, and
stale/foreign tokens fail safely. Joins reference already-created tokens, so
this API constructs acyclic graphs. It does not detect opaque host wait cycles
or guarantee that an external operation will finish; use deadlines,
cancellation and disposal for those lifetimes.

The native demonstration admits 128 request frames and inherits the reactor's four transport operations per connection; its two HTTP tasks plus timer fit that limit. These are bounded prototype policies, not production throughput targets. The owner-ID allocator and stores currently require single-loop access; multi-loop sharding/thread-safe allocation remains B027 work. Variable-length/general reference-bearing task payloads need additional ownership/storage design. Native HTTP remains the existing restricted loopback GET transport.

Task completion alone does not render or commit GSX signals. B004 now generates bounded scalar function continuations and an optional single-owner async signal bridge over this runtime. General ownership and pending/error boundaries remain work. B003 itself does not parse `await` or async signal expressions. Streaming iterators, optimistic actions and resumable pending native I/O remain separate work.

The direct Wasm compiler rejects one form of deeply nested default construction used during development. Shared task frames therefore use explicit factories (`empty`/`begin`), which compile on both targets. This workaround is local and does not require adding pointers, GC or a JavaScript application model.

## Run and evidence

```bash
python3 scripts/build-reactor.py
make run
# Open http://127.0.0.1:5575/typed-tasks
npm test -- --tasks-only
npm test
```

Native endpoints are `/typed-tasks/join`, `/fail`, `/deadline`, `/collect` and `/decode` under the same prefix. The `/typed-tasks` browser page invokes the same shared model directly in Wasm. Starting a replacement disposes the previous scope and drains its cancellation commands before replacing the owned frame.

The focused suite passes **74 checks**: 26 semantic cases on native Goose, the same cases on Wasm, cross-target output/memory checks, native/Wasm type-rejection checks, real native/browser HTTP overlap, fail-fast/collect-all/deadline/decoding behavior, disconnect cleanup, supersession, an adapter ignoring abort, bounded bodies, and Chromium/Firefox integration. [Evidence](../../results/tasks-checks.json). The native example overlapped delayed 300 ms and 500 ms endpoints and joined in **506 ms** in the recorded run; this establishes overlap, not a general performance comparison. The full suite passes **383 checks**. The same 26 native core cases pass ASan/UBSan with this environment's unsupported leak detection disabled: [sanitizer evidence](../../results/tasks-sanitizer-checks.json).

The page-level demo module is **53,810 bytes raw / 27,201 bytes gzip**, excluding the host/vendor helpers and CSS. It is served uncompressed by the prototype. No cross-framework size advantage is claimed.
