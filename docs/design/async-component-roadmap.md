# Async component ownership, boundaries and streaming

Requirements expanded December 11, 2026 at Toby's request. This document
details existing B004/B005/B007/B010/B011/B020/B026/B052 work; it does not add
implemented capabilities or authorize starting all of them.

Solid 2.0 remains the behavior/API reference. Leptos informs native/Wasm
ownership, server/client agreement and delivery engineering. Existing accepted
Gandr decisions are identified below; proposed implementation gates and open
spellings remain review items. Do not restore the removed resource/Suspense API.

## What already works

- B003 supplies typed owned tasks, parallel I/O, cancellation and stale-result
  protection. B004 generates bounded async function frames and async signals.
- Several static components may contain async signals with separate static lifetimes
  and dependency-coherent publication groups.
  Completed native SSR resumes in Wasm without refetch, and refresh retains a
  coherent view. Child retirement is available through renderer/test interop; dynamic mounting
  and DOM removal are not supplied.
- B010 retains synchronous keyed rows and local state in its bounded profile.
- B054 has handwritten output producers, immediate identities, nested streams,
  HTML slots/patches and bounded scheduling. Its browser demo is not compiled
  streaming SSR from ordinary GSX.

The missing work connects these foundations into a general component model.
Independent request dispatch alone does not establish component lifetimes,
boundary publication, dynamic mounting or HTTP streaming.

## 1. General async component ownership — B007/B004

The [independent static child slice](independent-async-children.md) now implements
a bounded subset of these requirements. Broader dynamic/output ownership remains
open; do not treat the section as wholly implemented.

An owner determines how long a component's state, pending computations,
subscriptions, effects and output remain valid. It is a framework lifetime,
not a Goose memory arena or an executing C stack frame.

Accepted direction:

- Invocation establishes an immediate renderer-neutral output identity. Eligible
  work starts when invoked, independently of when its output is consumed.
- A ready synchronous child runs inline where practical. Async-capable children
  also perform ready work directly, suspend at real dependencies/capacity waits
  and allow eligible siblings to proceed. No task or heap node per HTML tag is
  required. Fairness/checkpoints still bound large synchronous expansions.
  Preserve synchronous side-effect sequencing; dependency scheduling does not
  authorize arbitrary reordering of user operations.
- Returning the initial shell transfers live rendered work to its render owner.
  Initial producer completion, completion of child setup and mounted lifetime
  disposal are distinct. A parent finishing its initial output must not cancel
  children that still belong to the mounted view.
- Ownership and dependency edges have distinct jobs: a consumer can depend on
  shared data without owning every other consumer or cancelling their work.

Required implementation details:

- Allocate child owners as needed, with parent/slot/key identity and a generation
  check. Logical component ownership need not equal DOM ancestry or the current
  static compiler field layout. Reuse B003/B054 identities and cancellation
  mechanisms rather than introducing another incompatible task scheduler.
- Capture values, cleanup registrations and tracking context in owned frames
  across suspension. Do not retain a temporary C-stack handler or one ambient
  dependency collector across an await.
- Give each affected publication scope coherent staged state. An independently
  updating sibling must not always be held by the current page-wide owner.
- Disposal detaches subscriptions/events, requests cancellation of exclusive
  work and prevents later publication. Drain host completions before reusing
  backing storage; cleanup executes once. Shared work remains alive while a
  valid consumer still requires it.
- Failed construction and abandoned/unattached handles also need cleanup.

Open: concrete owner/output types, component async marking, unattached-handle
lifetime, multiple attachment restrictions, async cleanup contracts and capacity
configuration. These are not settled by naming an internal struct.

Acceptance: two siblings overlap requests; refreshing/removing one leaves the
other usable; parent initial EOF preserves pending descendants; disposing the
parent retires them; a late completion cannot update a reused child slot.
Run the same lifecycle cases in native Goose, Wasm and both browsers.

## 2. Dynamic children — B010/B011/B006/B007

Dynamic children include branches that appear/disappear, keyed rows added or
removed at runtime, and nested components whose own async work can outlive a
single scheduler turn. This extends the current bounded synchronous keyed slice.

Required behavior:

- Start a branch once its selecting input is known and the branch is active.
  Do not start both branches speculatively. A descendant whose existence or
  inputs depend on unresolved data has a genuine dependency.
- Retain the owner, local state, DOM and pending work for a compatible keyed
  child moved within its list. A prop change updates that child and retires
  obsolete dependent work; it does not automatically recreate all siblings.
- Removal disposes the removed subtree. Reusing its key later creates a new
  generation; old requests, queued events and output patches remain invalid.
- Keep key scope local to its parent/list and reject duplicates transactionally.
  Generalize nested ownership without assuming eight slots or a 63-field page
  as the permanent representation. Explicit resource bounds still apply.
- Represent insertion, replacement, removal and moves explicitly. The current
  append-only initial-output protocol cannot stand in for reactive replacement.
- Forward typed children/slots without invoking a child twice or losing its
  owner. Static Markdown substitution does not prove runtime slot ownership.

Open: first supported branch construct and exact surface API; preservation versus
recreation when a component type changes; general children/slot types; callback
and reference lifetimes across dynamic mounts.

Acceptance: remove a loading row, reorder another and add a replacement; retained
rows keep state, removed work is cancelled, late patches/events are rejected,
and a nested list does not leak owners across repeated mount/unmount cycles.

## 3. Loading, Errored and Reveal — B005/B052

These describe visibility and recovery over the same graph and owners. They do
not replace ordinary async functions with a separate fetch/resource authoring
model. Solid's reference semantics below are targets for adaptation; the exact
Gandr props, fallback child types and reset callback signature are not selected.

### Loading

Current first slice: [Loading contract](loading-boundaries.md), source-backed
`/examples/loading`, Learn `/docs/concepts/loading` and Reference
`/docs/reference/loading`. It supplies nested nearest-boundary first-readiness fallback and
retained refresh; the requirements below remain the broader target.

The target distinguishes a subtree that has never become ready from an already
visible subtree being refreshed. Show a fallback for first readiness; normally
retain existing content during refresh and expose pending progress separately.
Solid also provides an explicit dependency-based way to re-enter its fallback;
we need to specify the corresponding Gandr contract before implementing it.
See [Solid Loading](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/).

Requirements include nearest-boundary readiness, nested fallbacks, coherent
publication with the triggering change, and no accidental loading waterfall.
A fallback must be available independently of the blocked result. An async
fallback needs its own valid enclosing readiness/error handling.

Open: pending-indicator API, explicit fallback-reset spelling, initial root
behavior without a Loading boundary and retained-content ownership during a
staged replacement. Current fire-and-forget refresh must stay quiet unless a
separately agreed visible-pending mechanism requests otherwise.

Acceptance: first mount shows fallback; siblings start concurrently; refreshing
ready content retains it; a newly activated branch has correct first-readiness
behavior; nested pending data does not unnecessarily blank an unrelated region.

### Errored

Route render/dependency failures to an appropriate enclosing error boundary.
Solid's reference includes reset/retry and escalation when fallback rendering
itself fails; event-handler errors require their own handling. During its reset
retry the error fallback remains visible until recovery. See
[Solid Errored](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/).

Gandr must retain typed failure storage and handler ownership across suspension,
without unwinding a C stack that has already returned. Cancellation/disposal is
a separate outcome. Downstream computations must not run on failed inputs.
Retry starts a new valid attempt; no stale result can clear a newer error.
Server error data must use an explicit safe wire representation. A completed
server-rendered error state must not silently refetch during activation.

Open: public error types, reset callback lifetime, retry scope, interaction with
retained ready content, fallback failures and server/client error codecs.
The existing refresh action does not yet return a settled retry promise.

Acceptance: reject before and after shell publication; the correct boundary
handles each case; retry recovers or reports another failure; cancellation shows
no application error; a failing fallback reaches an ancestor; siblings survive.

### Reveal

Reveal coordinates when eligible sibling boundary results become visible while
their computations continue concurrently. Solid's reference policies are
sequential registration order, a group release once direct slots have first
content available, and independent natural completion. Its default is sequential;
nested groups occupy a slot in their enclosing group. See
[Solid Reveal](https://docs.solidjs.com/reference/solid-js/components-jsx/reveal/).

Do not turn reveal ordering into sequential request execution. Specify direct
slot membership through nested boundaries, dynamic registration/removal, errors,
fallback visibility and coherent release in native SSR and browser updates.
Outer coordination must not wait for every deeply nested pending descendant.

B126 now implements the first bounded policies and literal props, direct Loading membership, collapsed tails and whole-group conditional lifetime reset; see [contract](reveal-boundaries.md). Nested groups, dynamic registration and the precise combined handling of errored/cancelled members remain open. Follow the current
Solid contract instead of inferring membership from arbitrary DOM ancestry.

Acceptance: a slow first slot and fast second slot start together; visibility
matches each policy; nested groups compose; removing/failing a slot cannot leave
the group permanently held. Native and client membership/release must agree.

## 4. Compiler-generated output and streaming rendering — B004/B020

The goal is to author normal GSX and ordinary async functions. The compiler
generates the producer frames currently handwritten in B054.

Required pipeline:

1. Register the component's output identity before waiting for its payload.
2. Emit/coalesce available static structure and register eligible child outputs.
   Suspend the producer only where dependencies or capacity require it.
3. Let an HTML interpreter serialize typed output in valid structural order.
   Preserve the renderer-neutral component contract; HTML bytes are downstream.
4. Apply the agreed shared initial-render deadline at a pending frontier. Emit
   stable slots/fallbacks and continue the shell; later route content to those
   slots. Do not restart a wait budget for each component or row, or cancel a
   query just because the renderer stopped waiting for its first result.
5. Frame later output with boundary/owner identity, generation and ordering.
   Install parent anchors before child patches; reject stale or duplicate work.
   HTML parsing contexts and escaped content must agree with the browser DOM.
6. Connect incremental native HTTP writes, transport drain/wakeup and disconnect
   cancellation. Current complete-response SSR and the browser region demo do
   not establish this transport integration.
7. Deliver a versioned browser activation/handoff record with coherent state,
   matching page Wasm, structural identity and ownership information.

Dynamic-owner resumption needs validated owner/slot/key tables and generation
reconstruction. Today's fixed root-state image does not establish an ABI for
growable component graphs or permission to copy native addresses into Wasm.

Reveal controls visible release. The renderer's wait deadline controls how long
initial serialization waits. Operational I/O deadlines control task failure or
cancellation. Keep those three policies distinct.

Pending host work cannot be transferred by copying linear memory: sockets,
native continuations and host handles need an explicit completion/continuation,
RPC or intentional-restart policy. Preserve no-refetch activation for completed
results. Handoff of unfinished work remains an open contract, including server
owner retirement, disconnects and duplicate side effects.

Open: exact node/patch ABI for reactive replacement and keyed moves; clock origin
and nested deadline caps; error/status handling after headers have been sent;
stream termination; partial-state activation; no-JavaScript policy for late
patches. Page-level Wasm remains the initial packaging boundary.

Acceptance: generated Dashboard/Profile/Orders code sends a useful shell before
a held child resolves, starts eligible siblings first, preserves DOM order while
results finish out of order, handles failure/disconnect, and activates completed
state without duplicate requests or handlers. No handwritten producer graph
may substitute for compiling the actual authored example.

## 5. Backpressure and safety gates — B026/B051

Bound owners/frames, ready work, I/O admission, output records/bytes, deferred
patch assembly and the native transport's unsent bytes. A bounded stream alone
does not bound the rest. Reserve progress capacity so a blocked parent cannot
consume the resources a child needs to finish. Park blocked work and coalesce
wakeups; avoid one queued callback per emitted tag or retry-by-spinning.

Use cooperative execution budgets/checkpoints. Async marking and timeouts do
not preempt an arbitrary CPU loop or blocking foreign call. State actual limits
and isolation policy; no universal deadlock-freedom guarantee is implied.

Acceptance: slow-reader and disconnect stress tests, one-I/O-permit progress,
bounded large-list admission, nested-parent progress, generation reuse and
native ASan/UBSan plus executed Wasm cases. Demonstrate steady resource reuse
after repeated mount/refresh/dispose, not merely short successful output.

## 6. Proposed implementation gates

| Gate | Deliverable | Prerequisites |
|---|---|---|
| Independent owners | Static siblings with separate lifecycle/publication scopes | B003 plus existing B004/B054 foundations |
| Dynamic ownership | One agreed branch form and async keyed children | Owner identities, B006/B010/B011 contracts |
| Basic boundaries | First readiness, typed failure and owned retry | Owners, B052 failure/recovery contract |
| Generated output | GSX produces B054-style output without handwritten frames | B004 lowering and owner/output ABI |
| Native streaming | Real incremental HTTP, shared deadline and handoff | Output, B020/B026, safe boundary/error framing |
| Reveal parity | Selected ordering policies and nested membership | Boundaries and consistent server/client identities |

These are dependency gates, not new completion claims or automatic reprioritizing
of the current pickup. Some generated-output work can proceed before all dynamic
UI is supported if its subset is explicit.

Each delivered gate needs an actual source-backed example, native/Wasm parity,
applicable Chromium/Firefox checks and Learn/Reference documentation. Extend the
Solid compatibility ledger and review [Par adoption](par-adoption-review.md) at
async-pipeline/streaming/representative-app milestones.

## References and decision links

- [Solid 2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md),
  reviewed December 11: first-readiness boundaries, built-in async coordination
  and removed legacy APIs. This document does not select new Gandr spellings.
- [Leptos ownership](https://book.leptos.dev/appendix_life_cycle.html) and
  [SSR modes](https://book.leptos.dev/ssr/23_ssr_modes.html): lifecycle and
  server/client engineering references, reconciled with Goose's memory model.
- [Accepted component/Par direction](par-design-discussion.md),
  [component expansion target](component-stream-example.md),
  [existing output runtime](region-runtime.md),
  [current async signals](async-signals.md),
  [compatibility ledger](solid-compatibility.md),
  [burndown](burndown.md).

## Conditional-mount checkpoint — December 11

[Conditional children](conditional-children.md) implements a bounded Show slice
with real DOM removal, fresh generations and child source resets. It extends
static owner allocation; it is not general nested/dynamic lists or B054 output
stream lowering. First-mount publication retains absence until ready, without
claiming Loading/fallback semantics. Keep the broader requirements above open.

December 12 B052/B005 design review: [consolidated proposal](error-boundary-review.md), [typed failure investigation](typed-failure-proposal.md) and [Errored API investigation](errored-api-proposal.md). Named fallback/reset, public FailureInfo and async-attempt state retention are recommendations awaiting review; no Errored runtime/compiler support was added.

## Initial-render wait configuration discussion

Requested: rational framework/application default, shared ordinary-Goose
configuration, page overrides and possible component/boundary overrides.
Recommended first contract: default0ms provisionally; a page override selects
one shared budget from initial-render start; optional local caps can only shorten
the page/ancestor deadline. Traversal must never restart per-component waits.
Use-site boundary policy is preferable to component implementation metadata.
Global/page controls are the first useful surface; local syntax is not selected.
This is B020/B110 design, not implemented settings or an approved new default.
See the latest Par discussion for the timeline example and open precedence/API
choices. Preserve separate query timeouts, header/status prerequisites and Reveal.
