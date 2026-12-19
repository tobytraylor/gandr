# Reactive scheduling: scalar implementation contract

The next core step after the stream aside is B002: close the immediate-write mismatch before compiling async computations. Solid 2.0's [scheduling explanation](https://docs.solidjs.com/concepts/reactivity/#when-updates-land), [flush](https://docs.solidjs.com/reference/solid-js/reactivity/flush/) and [latest](https://docs.solidjs.com/reference/solid-js/reactivity/latest/) are the references. Its maintainer also confirms [latest sees staged scalar writes](https://github.com/solidjs/solid/issues/3215).

## Implemented contract

- Committed state remains the versioned SSR/resumption image. A separate, owned write queue holds tentative source values; transient writes are not serialized as committed data.
- Ordinary reads in event expressions see committed source/memo values until flush. `count = count + 1` twice before a flush therefore stages the same answer twice.
- Compound assignment and increment/decrement update the latest queued target value. Their other operand reads remain committed. `count++` twice accumulates two increments. Legacy functional updater parameters also receive the latest queued target value; ordinary names inside the updater retain committed-read semantics.
- All staged sources commit together, then dependent scalar memos settle in declaration order. Equal final values suppress downstream work; writing back to the committed value cancels that pending change.
- Browser event dispatch stages writes and requests a generic microtask wakeup. One callback drains all writes staged before it. Goose performs source/memo commit, DOM updates, then untracked effect application. JavaScript owns only callback scheduling and cancellation, not reactive values.
- `flush()` inside an event explicitly commits and publishes before subsequent event statements. Exported client `flush()` supplies the same imperative boundary to hosts/tests. The native model exposes a write queue, staging and commit, with a convenience `apply` that flushes one event turn.
- `latest(expression)` reads a projected copy containing staged source values and recomputed scalar memos, without publishing, consuming the queue or running effects. Initial source syntax supports this within event expressions; pending async values/views remain future work. Ordinary `untrack` removes dependency tracking, not the committed-read rule.
- Disposal drops queued writes and makes scheduled callbacks harmless. Invalid snapshots never activate a scheduler. Each Wasm application instance owns its own write queue and callback scheduling state.

These rules deliberately change the old intra-event memo-read behavior. Existing tests must migrate to explicit flush boundaries or updated committed-read expectations, rather than preserving the mismatch behind a synchronous event wrapper.

`Scheduling.gsx` contains the executable source examples; [scheduling_native.goose](../../examples/reactivity/scheduling_native.goose) imports the same generated model as its Wasm client. Current fingerprints/manifests use format 4 while the committed binary envelope stays version 1. The main counter's resumed image remains 104 bytes.

## Wasm boundary and validation

Following the relevant [Leptos browser integration](https://book.leptos.dev/web_sys.html) and [ownership guidance](https://book.leptos.dev/appendix_life_cycle.html), browser wakeups are host capabilities and their lifetime belongs to the application owner. Goose owns pending values, memo computation and publication; JavaScript merely deduplicates a `queueMicrotask` callback and invalidates it on disposal. No Rust ABI or callback representation is assumed. Native/Wasm and real-browser tests verify the Goose-specific implementation, including rejected snapshots, preserved initial DOM and safe disposal.

`npm test -- --solid-only` runs the compiler/native fixtures, component browsers, effects and [14 scheduling checks](../../results/reactive-scheduling-checks.json). Two additional Chromium/Firefox cases in [component checks](../../results/solid-checks.json) verify actual same-turn batching. With the subsequent [typed task runtime](task-api.md), the full suite passes **383 checks**. Six native scheduling subcases also pass ASan/UBSan; unsupported LeakSanitizer is disabled and recorded in [sanitizer evidence](../../results/reactive-scheduling-sanitizer-checks.json).

## Explicit remaining scope

This step is scalar scheduling groundwork, not full Solid 2.0 conformance: async held frames, staged dynamic dependencies, optimistic lanes/actions, general effect cleanup and a native server-loop wakeup adapter remain separate work. The bounded synchronous callback/nested `flush() { ... }` slice is implemented: trailing-block writes drain at block return, nested scopes drain at their own return, and outer code resumes with committed reads. The arrow callback spelling is rejected as a duplicate syntax. It does not resolve async work, support return-valued callbacks, or add the separate `onFlush` primitive; async-view and collection profiles reject it. The standalone stream event queue keeps its own occurrence semantics; it must not be silently coalesced like scalar signal writes.

The authoring form is deliberately one Goose-style trailing block:

```gsx
onClick={() => {
    count = 1;
    flush() {
        count = 2;
        seen = count;       // still reads the committed value
        flush() { count = 3; }
        afterNested = count; // sees the inner committed value
    }
    afterScope = count;      // sees the outer committed value
}}
```

Writes already queued before entering the scope participate in its drain. A
scope that leaves no pending writes does not schedule another host microtask;
writes after the scope follow the ordinary event queue. The current slice does
not provide a callback return value, async waiting, `onFlush`, action/onSettled
integration or record-draft scope semantics.

## Bounded async-view extension, December 9

The separate [async signal profile](async-signals.md) retains the previous coherent whole-owner frame while user-defined async functions resolve. Source writes remain queued across refreshes; supersession cancels old owned work, newer unflushed writes cannot be discarded by completion, and accepted sources/results/memos publish before DOM/effects. Source-only event latest remains available. Async-dependent latest/untrack and event-source flush are rejected pending their scoped suspension contracts; host flush starts a held update. Completed native SSR resumes without fetching. This is one static scalar owner, not general Loading/Errored/Reveal, dynamic tracking or full B002 conformance.

## Browser history lifetime

December 10 B102 fixes blank pages on Back/Forward: the host must not call
component disposal merely because `pagehide` fires. When `event.persisted` is
true, the browser is keeping the document for history; retain its DOM, Wasm
instance, event listeners and owned state. Final/nonpersisted exits and explicit
component removal still dispose normally. The pagehide listener must survive
repeated cache transitions rather than using a one-shot registration.

The same guard applies to Solid, customer, graph, task and region demo bridges.
It does not add client routing or guarantee that a browser chooses to cache a
page. [MDN pagehide](https://developer.mozilla.org/en-US/docs/Web/API/Window/pagehide_event)
describes persisted transitions. [History checks](../../results/history-checks.json)
exercise persisted events deterministically and actual Back/Forward traversal in
Chromium/Firefox, including the cold-reload path. Existing pending task/deadline
semantics are retained; this does not promise arbitrary I/O survives cache eviction.

## Pending reads and unrelated local writes — December18

The single-owner default async-view path now retains an in-flight request when
new synchronous source writes do not change any of its compiler-known async
inputs. The conservative dependency closure includes intervening memos and
upstream async values. Classification compares desired queued values against
the current held frame, not just write-mask bits: already-applied input writes
remain in that mask until publication. Missing queued bits mean the published
source value, including a local write reverted during a pending refresh.

No helper is evaluated speculatively to classify the update. Affected async
inputs retain the prior cancellation/reversion path; failed-frame recovery and
conditional/multi-owner scheduling are not rewritten by this bounded fix. Current
and newer local writes still publish coherently with ready results. Native/Wasm
checks exercise both independent focus changes and a changed async input through
a memo; two real browsers verify the unchanged request survives focus changes.
Follow up within B002/B004 on duplicated single-/multi-owner scheduling paths and
broader cross-job invalidation rather than claiming general scheduling parity.
