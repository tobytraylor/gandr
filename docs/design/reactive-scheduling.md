# Reactive scheduling: scalar implementation contract

## Reusable behavior and React hooks — December20 recommendation

This discussion records a recommendation, not a new accepted authoring API.

React hooks combine reusable behavior with React's rules for identifying state
across repeated component calls. Gandr already assigns persistent signal storage
and dependency relationships during compilation. Prefer the existing signals,
effects with explicit cleanup, typed async functions, streams and ordinary Goose
library functions rather than a second hook naming/calling convention.

Timers, subscriptions and external clients still require a lifetime: stop them
when their inputs change or their containing component ends. This is distinct
from requiring a React hook mechanism. The bounded effect helper/scalar cleanup
form is implemented; arbitrary helper-created reactive graphs, captures and
general reusable lifetime composition remain unfinished. Do not imply every
ordinary function can already declare reactive state or register cleanup.

References: [React rules of hooks](https://react.dev/reference/rules/rules-of-hooks)
and [effect setup/cleanup](https://react.dev/reference/react/useEffect).
Solid calls reusable reactive functions
[custom primitives](https://docs.solidjs.com/guides/custom-primitives/); its
current owner/lifetime and setup/cleanup distinctions are a useful reference,
not an automatic import of all its APIs into Gandr.
Rechecked Awesome Goose and Goose Index; reuse the adopted task/stream and
Goose helper foundations here. No additional library or migration is selected by
this discussion.

The next core step after the stream aside is B002: close the immediate-write mismatch before compiling async computations. Solid 2.0's [scheduling explanation](https://docs.solidjs.com/concepts/reactivity/#when-updates-land), [flush](https://docs.solidjs.com/reference/solid-js/reactivity/flush/) and [latest](https://docs.solidjs.com/reference/solid-js/reactivity/latest/) are the references. Its maintainer also confirms [latest sees staged scalar writes](https://github.com/solidjs/solid/issues/3215).

## Implemented contract

- Committed state remains the versioned SSR/resumption image. A separate, owned write queue holds tentative source values; transient writes are not serialized as committed data.
- Ordinary reads in event expressions see committed source/memo values until flush. `count = count + 1` twice before a flush therefore stages the same answer twice.
- Compound assignment and increment/decrement update the latest queued target value. Their other operand reads remain committed. `count++` twice accumulates two increments. Legacy functional updater parameters also receive the latest queued target value; ordinary names inside the updater retain committed-read semantics.
- All staged sources commit together, then dependent scalar memos settle in declaration order. Equal final values suppress downstream work; writing back to the committed value cancels that pending change.
- Browser event dispatch stages writes and requests a generic microtask wakeup. One callback drains all writes staged before it. Goose performs source/memo commit, DOM updates, then untracked effect application. JavaScript owns only callback scheduling and cancellation, not reactive values.
- `flush()` inside an event explicitly commits and publishes before subsequent event statements. Exported client `flush()` supplies the same imperative boundary to hosts/tests. The native model exposes a write queue, staging and commit, with a convenience `apply` that flushes one event turn.
- `latest(expression)` reads a projected copy containing staged source values and recomputed scalar memos, without publishing, consuming the queue or running effects. Source syntax supports this within event expressions; the bounded async preview extension below adds ready-result reads with a retained published fallback. Ordinary `untrack` removes dependency tracking, not the committed-read rule.
- Disposal drops queued writes and makes scheduled callbacks harmless. Invalid snapshots never activate a scheduler. Each Wasm application instance owns its own write queue and callback scheduling state.

These rules deliberately change the old intra-event memo-read behavior. Existing tests must migrate to explicit flush boundaries or updated committed-read expectations, rather than preserving the mismatch behind a synchronous event wrapper.

`Scheduling.gsx` contains the executable source examples; [scheduling_native.goose](../../examples/reactivity/scheduling_native.goose) imports the same generated model as its Wasm client. Current fingerprints/manifests use format 4 while the committed binary envelope stays version 1. The main counter's resumed image remains 104 bytes.

## Wasm boundary and validation

Following the relevant [Leptos browser integration](https://book.leptos.dev/web_sys.html) and [ownership guidance](https://book.leptos.dev/appendix_life_cycle.html), browser wakeups are host capabilities and their lifetime belongs to the application owner. Goose owns pending values, memo computation and publication; JavaScript merely deduplicates a `queueMicrotask` callback and invalidates it on disposal. No Rust ABI or callback representation is assumed. Native/Wasm and real-browser tests verify the Goose-specific implementation, including rejected snapshots, preserved initial DOM and safe disposal.

`npm test -- --solid-only` runs the compiler/native fixtures, component browsers, effects and [14 scheduling checks](../../results/reactive-scheduling-checks.json). Two additional Chromium/Firefox cases in [component checks](../../results/solid-checks.json) verify actual same-turn batching. With the subsequent [typed task runtime](task-api.md), the full suite passes **383 checks**. Six native scheduling subcases also pass ASan/UBSan; unsupported LeakSanitizer is disabled and recorded in [sanitizer evidence](../../results/reactive-scheduling-sanitizer-checks.json).

## Explicit remaining scope

The current [B002 completion audit](../roadmap/B002.md#completion-audit--december26)
separates existing bounded behavior from lifecycle, transaction and dynamic
ownership work. In particular, Solid 2 forbids `flush()` inside an action or
`onSettled`; preserving that restriction is not a missing feature. Gandr's
former profile-wide action restriction was broader than that contextual rule.
Ordinary action-page event flushes now use the owner publisher as described
below. Collections already expose statement
flush; their callback/draft and async ownership integration remains separate.

### One-shot lifecycle callbacks — December26

The [lifecycle foundation](lifecycle-scheduling.md) supports `onFlush` and
`onSettled` for admitted static owners. `onFlush` runs after publication and
ordinary effects without waiting for held requests; each registration is its own
update. `onSettled` waits for readiness/publication and queues callback writes
while reads retain the settled snapshot. SSR is inert, client setup activates
once, and disposal clears pending callbacks. These are one-shot registrations,
not recurring effects. Dynamic owner/store integration and full async mutation
transactions remain open under B002. Earlier slice-specific exclusions below
describe their original proofs.

### Host-neutral scheduler boundary — B002 bounded increment

Generated native and browser hosts now use the same observation boundary in
`packages/runtime/tasks/async_tasks.goose`. `observe(scope)` reports whether
canonical work is queued, the next exact deadline, or a closed scope;
`take_work`, `advance` and `dispose` remain the existing queue, deadline and
scope operations. A disposed scope reports `CANCEL_READY` until its queued
`CANCEL_SCOPE` work is drained, then reports `CLOSED`; cancellation therefore
remains visible to the host. These helpers do not add a queue, worker, callback ABI or
authoring syntax. The native host remains responsible for libuv wakeups and
the browser host remains responsible for its microtask/timer callback. A host
must call `observe` again after consuming work or receiving a completion.

The focused proof covers queued work, dispatched deadlines, a pre-deadline
advance, exact-deadline timeout, timeout cancellation delivery and terminal
disposal in both native Goose and Wasm with identical output. This is the
shared host boundary, not yet boundary-scoped async ownership or async-view
`latest`/return-valued `flush` semantics.


This step is scalar scheduling groundwork, not full Solid 2.0 conformance: async held frames, staged dynamic dependencies, optimistic lanes/actions, general effect cleanup and a native server-loop wakeup adapter remain separate work. The bounded synchronous callback/nested `flush() { ... }` slice is implemented: trailing-block writes drain at block return, nested scopes drain at their own return, and outer code resumes with committed reads. The arrow callback spelling is rejected as a duplicate syntax. It does not resolve async work, define general returning component handlers, or broaden the separate `onFlush`/`onSettled` lifecycle foundation; async-view uses its separate owner-aware path below, while collection coverage remains open. The standalone stream event queue keeps its own occurrence semantics; it must not be silently coalesced like scalar signal writes.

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
writes after the scope follow the ordinary event queue. Return-valued
synchronous scopes are supported for direct scalar assignments:

```gsx
seen = flush() {
    count = 2;
    latest(count)
};
```

The final expression is copied before the scope drain; the queued writes are
then committed and the outer assignment is staged afterward. This bounded
synchronous slice does not cover collection profiles or record/list targets.
The static async-view owner path is described below; ordinary event handlers
in the action profile also accept these scopes. General callback return
projections and async waiting remain separate work. Flushes inside action or
`onSettled` bodies and active record-draft scopes remain rejected.

### Local event flush while an action is pending

An ordinary event handler on a static `--actions` page accepts statement and
return-valued flush scopes. Each drain commits its local writes through the
action owner and publishes DOM bindings before effects. The scope's result is
copied before publication and staged afterward; subsequent tail writes remain
queued for the normal commit. Pending server-action results remain pending,
and their later response settles through the existing action owner.

Handlers that launch a server action retain the existing restricted prefix:
they cannot flush between local preparation and the final action assignment.
Busy duplicate submissions cannot apply prefix writes. Disposal inside an
inline publisher marks the projected state inactive and discards the event
tail, so local queue copies cannot revive a closed owner.

[`ActionFlush.gsx`](../../examples/actions/ActionFlush.gsx) reuses the existing
optimistic-action server/capability fixture. `npm test -- --action-flush-only`
checks native publication/disposal, a resumed generated O2 Wasm client with a
controlled fetch and minimal DOM host, DOM-before-effect ordering, queued tail
writes, response settlement and source-located launch-prefix rejection with
output preservation. The existing six native/executed-Wasm action checks also
pass. This is not a browser-engine, full async transaction or lifecycle-hook
claim. Both Goose directories were rechecked; reuse the existing B003 task and
generated owner publisher rather than introducing another scheduler dependency.

The same bounded scope forms are accepted inside static, non-keyed synchronous
component callback bodies. Callback ownership remains with the declaring
component. Bounded keyed callbacks also support these scopes and recheck the
original owner generation after each drain; see [keyed callback flush](keyed-callback-flush.md).

## Bounded async-view extension, December 9

The separate [async signal profile](async-signals.md) retains the previous coherent whole-owner frame while user-defined async functions resolve. Source writes remain queued across refreshes; supersession cancels old owned work, newer unflushed writes cannot be discarded by completion, and accepted sources/results/memos publish before DOM/effects. Source-only event latest remains available. A bounded async-view event `flush() { ... }` now drains the owner inline: ready values can publish before the event returns, while pending values retain the prior committed frame and newer queued writes. Callback arguments are copied at each invocation entry, and a retired owner/generation aborts the remaining event tail. This does not fake completion of unfinished I/O. The owner-level async-dependent `latest(...)` projection uses ready values with the last coherent published fallback; the authored generated-client event path is tested for one component and two independent static children. A December23 cancellation-drain repair preserves retired programs until their queued cancellation is observed before job reuse; `tests/async_latest.py` checks native/Wasm cancellation and actual client preview, supersession, queued writes and disposal. The same static profile now qualifies scalar server-function RPC at this boundary: native SSR runs the generated server body and the generated client sends typed POSTs while retaining the prior frame during pending work. See [`FlushComponent.gsx`](../../examples/server_functions/FlushComponent.gsx) and [`server_function_flush.py`](../../tests/server_function_flush.py). That proof uses mocked fetches with actual Wasm. The additional `tests/server_function_flush_http.py` executes the same authored callback example through the unchanged libuv HTTP transport in Chromium and Firefox, retaining views while real POST requests are held and verifying that supersession/disposal close the unreplied backend requests. This is controlled loopback evidence, without a production deployment claim. Actions/onSettled bodies, collections, dynamic owners, `onFlush` and general async suspension remain outside this qualified slice. Completed native SSR resumes without fetching. This remains a bounded scheduling increment, not general Loading/Errored/Reveal, dynamic tracking or full B002 conformance.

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

The return-valued synchronous slice is verified by tests/flush_value.py and
its unmodified client Wasm resuming a native State[1] image. Committed number,
text and boolean snapshots are captured before their source drain; latest
previews use queued values. The host trace checks that each effect sees its
trigger's already-published DOM value. All queued changes in this example drain
inside the event, so no redundant host wakeup or later DOM publication occurs.
The outer assignment is still staged after its scope drain. Existing synchronous
non-keyed void component callbacks also support void and return-valued scopes;
the callback retains authority over its original owner's signals. Native-image
Wasm checks cover Unicode capture and per-publication DOM-before-effects.
Bounded keyed callback scopes perform a post-drain owner-generation check.
Static async-view events and callbacks use the owner-aware path above; collection
and dynamic-owner integration remain separate work. Flush is excluded from action/onSettled bodies.
