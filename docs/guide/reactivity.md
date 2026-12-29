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

The same private static profile accepts direct rendered `isPending(value)`
queries on a named scalar source/result/memo or readonly reactive prop. It tracks
an unrevealed source update while the old value remains visible; a bare refresh
alone does not mark pending. Queries update separately from held content/effects.
Initial SSR still waits for readiness. This slice rejects event/initializer/
lifecycle queries, mixed expressions, snapshots and boundary/dynamic owners.
`!isPending` is not a ready/error check. Action-result `isPending` retains its
existing completion semantics. No generic `isLoading`, `isReady` or error getter
has been added.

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

Runtime-sized synchronous collection rows support local i64/bool signals,
readonly memos and scalar prop forwarding. Seed independent state with
`signal count = untrack(user.start)`; derive with `signal doubled = count * 2`.
Keys retain state across reorder/prop replacement; reinsertion starts a fresh
generation. Row effects run after DOM publication and suppress equal values.
Synchronous row callbacks may take one readonly i64/bool argument, captured once
per call across a flush. Async-row callbacks remain zero-argument in this slice.
They may print or call a synchronous helper. Scalar helper handles use
`let subscription = subscribe(value); cleanup(subscription) { handle =>
unsubscribe(handle, value); }`. Cleanup copies scalar arguments and runs before
rerun/removal/disposal. Handles default to i64; annotate bool handles. Borrowed/
text captures and suspension are rejected.

Component row `onSettled` setup runs once per generation after DOM/effects.
Its scalar writes join a continuation; setup may own scalar cleanup pairs,
released in reverse order. Event callbacks cannot acquire handles. Direct events
register ordered onFlush/onSettled callbacks: each flush callback publishes
separately; settled callbacks share committed reads and one continuation.
Each generation allows 16 pending registrations; overflow rejects before writes,
and removal cancels callbacks. Named void zero-argument callbacks may nest calls
and lifecycle registrations, without recursion or escaping function values.
Root collection setup and nested lists remain unsupported. See
[client collections](../design/client-collections.md) for the complete contract.

Synchronous collections also support a readonly selected record and its scalar/
owned-text fields, forwarded through pure props to integer/boolean row memos.
Default-profile named selections carry bounds through eager unary/arithmetic
formulas, helper arguments and inline bindings; invalid index/list edits retain
queued work. Indices must be writable named integer sources. Conditional and
short-circuit forms keep their existing assertion behavior, and `untrack` seeds
remain independent. See
[selected projections](../design/selected-record-projection.md) for profile limits.

The separate `--collections --functions FUNCTIONS.gsx --support CAPABILITIES.goose`
shape admits one async i64 result per keyed row with one direct i64 item-member
argument, at most 32 rows. Changed arguments supersede work while visible props/
results stay coherent; removal cancels old generations. Loading uses intrinsic
fallback/content elements. `refresh(result)` retains the last ready value until
replacement. Scalar locals, async-derived memos and synchronous scalar cleanup
compose with readiness-gated effects. Named row handlers support plain flush
and onFlush/onSettled; flush callbacks use independent reads, settled callbacks
wait for ready results. Held setup reserves capacity. One lexical Errored may
wrap the async-declaring component; its intrinsic fallback accepts
`error: FailureInfo, reset: fn()`, renders direct error members and calls only
`reset()` from clicks. Retry retains fallback and rejects stale attempts/rows.
Unhandled failure closes the owner. Shared mutation transactions, returned row
flush scopes, row draft updates and SSR remain unsupported. See
[async collection rows](../design/async-collection-rows.md).

Keep effects for observable work after coherent publication. Do not use an
effect to repair a write ordering problem or to emulate a resource API. When
the compiler reports a reactive scheduling code, follow the diagnostic card
and preserve the documented source/derived boundary.

Read the [reactive scheduling design](../design/reactive-scheduling.md) and
[signal profile](../design/async-signals.md) for async refresh, cancellation,
stale generations, and the current restrictions.
