# Use signals and effects

Use the canonical signal syntax:

```text
signal count = 0;
signal doubled = count * 2;
signal local = untrack(prop);
```

Tracked reads make a read-only derivation. `untrack` reads without adding a
tracked dependency, so use it when an independent seed is intended. Ordinary reads observe committed
state. Scalar writes are staged during an event and committed atomically with
the derived values before the DOM and effects are published.

Optional annotations check existing types without changing reactivity:
`signal label: string = "ready"` and `let initial: i64 = untrack(count)`.
Ordinary component lets remain immutable snapshots; tracked initializers still
require `signal`. Scalar, bounded-string, declared/imported nominal-record and nominal-enum
annotations preserve their profile limits; they do not insert conversions. An
imported record annotation such as `helpers::Profile` uses that exact declared
type, not another record with similar fields.

Use `flush()` when an event must publish its queued writes immediately. Use
`latest(...)` only where the profile permits a preview of newer unflushed
writes; a preview is not a publication. Effects use the trailing-block form:

```text
effect(doubled) { value => print(value); }
```

Private static async-view owners also allow direct `latest(signal)` or
`latest(memo)` for supported input string values, checkbox/radio checked values,
and control disabled values. Readonly scalar props may forward that preview.
Only those controls update early; ordinary content and effects retain their
coherent frame. Use a named scalar directly, without mixed expressions. Initial
SSR still waits for ready data. UI/keyed boundaries, refs, Children, server
functions/actions, collections and streaming are excluded from this slice.
See [latest](../reference/latest.md) for the exact control and profile limits.

For one static component in the default, private async-view or action profile,
`onFlush() { count += 1; }` schedules one callback after publication and ordinary
effects, without waiting for held requests. `onSettled() { ready = true; }` waits
for settlement; its reads use the settled snapshot and its writes join the
continuation. Component-level `onSettled` is client setup; SSR does not run it.
Use existing writable scalar/bounded-string signals. Dynamic/UI boundaries,
collection event registrations, borrowed captures, helper calls, cleanup and
nested flush scopes are not yet supported in these callback bodies. Collection
row setup has the separate synchronous slice below. `flush()` is forbidden inside
`onSettled`. Queues allow 16 registrations and reject overflow atomically.

The source-backed effect example is inserted by the guide generator:

<!-- example: doc-effects -->

Client collection events also support `flush() { ... }` and i64/bool returned
scopes. The final expression reads committed values before the drain; its
receiving assignment queues afterward. `latest`, held async work and drains
across a still-borrowed raw draft are not supported there.

Runtime-sized collection rows support local i64/bool signals in static child
components. Use `signal count = untrack(user.start)` for an independent seed and
`signal doubled = count * 2` for a read-only memo. Named row-local scalar values
can flow through readonly child props; child memos track the original value
without copying its state. Keys retain local state across
reorder and prop replacement; reinsertion starts a fresh generation. A row
`effect(doubled) { value => print(value); }` runs after DOM publication and only
when the local scalar trigger changes. One synchronous helper call is also
supported. Row effects may instead use scalar helper handles with the existing
`let subscription = subscribe(value); cleanup(subscription) { handle =>
unsubscribe(handle, value); }` form. Scalar cleanup arguments are copied at setup;
cleanup runs before rerun, removal and disposal. Handles default to i64; annotate
bool handles explicitly. Cleanup cannot suspend or capture borrowed/text values.
Component-level `onSettled() { ready = true; }` is also available in synchronous
row children. It runs once per fresh generation after DOM/effects; scalar writes
publish as one continuation before `flush()` returns, with committed RHS reads.
Setup may acquire scalar handles with the same `let`/`cleanup` pairs as effects;
their copied scalar arguments remain owned until row removal/disposal. Cleanup
runs in reverse order and a handle returned after disposal is released immediately.
Event callback bodies cannot acquire handles. Retained keys do not rerun setup,
and disposal cancels pending callbacks. There are at most 16
static lifecycle sites per template, without a 16-row limit. Direct row events
can register `onFlush`/`onSettled` with scalar assignment bodies. Registrations
preserve call order across rows; each flush callback publishes separately,
while settled writes share one continuation and committed reads. Each row
generation allows 16 pending registrations; overflow rejects the whole event
before any writes, and removal cancels pending work. Named local `fn change()`
callbacks may group row event/setup actions, including nested calls; repeated
calls register distinct callbacks. Lifecycle bodies may register nested hooks;
settled children share the prewrite snapshot and flush children publish after
that continuation. Callback capacity is reserved before body writes. Named
functions are void and zero-argument, with no
escaping function values or recursion. Root collection setup and nested lists remain unsupported.

A separate `--collections --functions FUNCTIONS.gsx --support CAPABILITIES.goose`
shape admits one async i64 result per row, called with one direct i64 item member. Keys retain row identity; changed
arguments restart work while visible props/results stay one coherent snapshot.
Use Loading with intrinsic fallback/content elements; pending results are not
zeros. Retained keys retain requests, while removed generations cancel them.
A direct row event may call `refresh(result)`: the previous ready value stays
visible until the replacement settles, and superseded requests are cancelled.
This shape allows at most 32 rows. Scalar locals, async-derived memos and
synchronous scalar helper cleanup are supported; dependent effects wait for
ready data. Named void zero-argument row handlers may use plain flush and
onFlush/onSettled registrations. onFlush bodies use independent scalar reads;
onSettled waits for ready results. Held setup reserves queue capacity, and
removed generations lose their callbacks. Shared mutation transactions, returned
row flush scopes, row draft updates and SSR remain unsupported. A row may wrap the async-declaring component
in `Errored fallback={Failure}`; its pure intrinsic Failure component takes
`error: FailureInfo, reset: fn()`, renders direct error members and calls only
`reset()` from click handlers. Retry retains the fallback; stale attempts and
row generations reject. Without Errored, unhandled failure closes the owner.
See [async collection rows](../design/async-collection-rows.md).

Keep effects for observable work after coherent publication. Do not use an
effect to repair a write ordering problem or to emulate a resource API. When
the compiler reports a reactive scheduling code, follow the diagnostic card
and preserve the documented source/derived boundary.

Read the [reactive scheduling design](../design/reactive-scheduling.md) and
[signal profile](../design/async-signals.md) for async refresh, cancellation,
stale generations, and the current restrictions.
