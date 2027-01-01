# Par design discussions

## December31 priority decision — SSG before additional render caches

Toby selects finishing the SSG/export and deployment-configuration story
(B100/B027) before pursuing cached shells/late slots, component-output caches,
compressed-fragment composition or new KV/R2 cache backends (B034/B114).
These proposals are intentionally deferred; preserve their research and existing
complete-page identity/gzip/Brotli support. First make static versus server route
selection, exported artifacts and adapter routing/capability validation clear.
This priority decision does not itself start a new implementation task.

## December30 pre-beta review: function coloring and transparent async

Latest cache discussion: the Goose-owned complete-response gzip increment now
passes real two-worker sockets and the existing compression/stream regression.
Toby authorized B114's first slice, which reuses existing
validated prerendered complete responses with bounded identity/gzip variants;
B034 then explores pure component HTML reuse with complete dependency keys;
streamed shell/encoded-fragment composition follows separately. Preserve existing
static-run coalescing and request-local owners/state. The B369/B362/B370/B371
short-term server queue now has B369's bounded sequential HTTP/1.1 reuse
implemented after a separate Slipstream lane and coordinator integration;
B362's immediate gathered-write/owned-suffix increment now passes real TCP,
stream/compression and keep-alive checks; B371 remains deferred. B114's first
complete-response cache and B370's
single-root buffer-reuse increment pass focused socket checks. B370 changes
justified code/storage choices, not a continuously adaptive runtime monitor.

Earlier server discussion: Toby selects proceeding with Goose-owned gzip and
proposes compiler-aware HTML/encoded component caches and partially prerendered
shells with late slots. The first complete-response integration is active under
B366; B034/B114 record the separate cache proposal. Preserve per-request owners,
bindings/resumption state and decoded-HTML patch ordering. Compression boundaries
need not coincide with components; gzip members and prepared Brotli fragments
are distinct codec-level options, not permission for arbitrary byte splicing.

Current server-efficiency investigation: gzip's shared exported Goose image
cannot become owner-local merely by opening it again. Evaluate ordinary
goose-compress calls within the owning Goose worker and a native encoded-byte
send seam, preserving the existing lease/default path until qualified. Keep
encoder/workspace state reusable and bound its aggregate size. Connection
reuse, immediate borrowed gather-write with copied-suffix fallback, allocation
churn and loop delay are the parallel per-request review; no new ABI, keep-alive
implementation, provider-sharing policy or multicore launcher is selected yet.

The codec feasibility control now passes interleaved live encoders and separate
Goose-worker gzip round trips. This supports the proposed ownership seam only;
HTTP/stream ABI, cancellation/cleanup, static parity and performance remain open.

Latest implemented increment: Brotli loader/encoder state and accounting are
per owner. Two actual Goose loops retain/compress independently; close/shutdown
releases only their resources. Gzip/auth/SQLite remain behind the exclusive
lease. B366 records the next proposed gzip/workspace and DB/auth decisions.

Latest direction: Toby authorizes starting the independent-owner-loop path,
with sticky request graphs, bounded auxiliary work, caller-owned workspaces
and a small native I/O bridge. B366 now ranks the remaining efficiency gaps.
The first increment now passes with actual Goose workers, local typed task
state, caller-owned buffers and identity-only transports;
full-feature provider isolation and shared application/database semantics remain
separate work. No same-port ingress or live-graph migration is selected.


Latest authorized increments: Toby approved B366's explicit-context first step
and moving suitable HTTP policy into Goose. Both are implemented and focused
checks pass; see transport-contexts.md. Normal
server behavior stays single-worker. Independent identity-transport contexts work,
while an exclusive lease guards still-shared codecs/auth/SQLite. RPC/auth header
policy now runs in Goose after the native event pump returns, before handler
dispatch; C retains framing, bounded body admission, responses and codecs.
Provider isolation, ingress and a multicore launcher remain future work.

Current topic resumed: transport.c ownership and Goose/C responsibility split.
Proposed sequence in B366: explicit per-owner contexts first, incremental Goose
policy/framing helpers, narrow libuv callback/retained-buffer C bridge, then a
real libuv caller-owned output experiment. The two implemented increments above
are authorized; remaining topology, ingress distribution and ownership work is
still discussion only.
Toby clarifies dogfooding as a rule for new code and suitable small migrations;
keep Python/doit website infrastructure rather than recreate its dependencies.

December30 deferred follow-up: B366 now includes Apache-style process recycling
and the ownership split between Goose policy and a minimal native transport
adapter. No recycling thresholds, process topology or C-to-Goose rewrite is
selected. Context isolation can be refactored in C independently of language
migration; FFI callback/borrow rules and underlying shared library state remain.

December30 correction: Toby meant one process with multiple CPU-scale threads,
not one process per CPU. B366 now compares N independent owner loops in one
process with process-per-worker deployment. Coordinator preference is evaluating
the former with explicit C/codec/DB/auth context ownership, without allowing the
current singleton to dictate topology. Start with bounded eligible-worker round
robin; least-active is a later measurable policy, not proof of actual CPU load.
This earlier discussion-only status is superseded by the latest independent-owner-loop direction above; same-port ingress and a general scheduler remain unselected.

December30 architecture clarification: B366 consolidates loop work, fixed-frame
storage/copies and multicore/transport ownership. Toby's process-per-CPU idea
is viable with one owner loop per process and many concurrent request owners;
multiple loop workers per process are not required. Live graphs remain sticky
to their owner in the present model; offloaded work returns checked messages.
Admission/load distribution and isolated job scheduling do not imply stealing
borrowed live request graphs. Go's scheduler P is not an OS process. Process
counts/affinity/ingress/helper pools remain design choices, not an implemented
launcher or adopted Go scheduler. B367 starts the separately requested read-only
background Python tooling inventory; no automatic deletions/rewrites.

December30 experiment closeout: two bounded native probes passed independently:
caller-owned growable workspace borrowed by interleaved core coroutine frames,
and synchronous borrowed socketpair writes with real short-write/would-block
assertions. See caller-owned-streaming-review.md and the sibling research
archive. No libuv integration, Wasm or performance result is claimed. Transport
means Gandr's socket/HTTP/event adapter: its connection state is separate per
connection, while one loop/table/queue/counters object serves the process.
The concern is multiple independent worker loops using that same C image,
not that normal concurrent requests share one response body or acquire one
mandatory global mutex. Separate processes have separate C state.

Latest authorized investigation: Toby requests a bounded caller-owned coroutine
prototype and review of direct contiguous-buffer output, including a possible
compression-to-network storage handoff. B020 records the scope: caller-owned
external buffers, fixed coroutine frames, synchronous borrowed nonblocking writes
first, no escaping borrowed C pointers. Current data stacks are compiler-owned
lifetime storage, not movable coroutine-owned runtime stack objects. Trial a
shared longer-lived owner and ready spans instead. He permits discussion of
library replacement if evidence shows scaling limits; B357 records adapter vs
library vs OS attribution, not a rewrite decision. No current function-color,
production ownership, or transport ABI change is accepted by these experiments.

December30 memory-pressure proposal: Toby asks whether out-of-order streaming
can drain ready output and recycle frame/buffer slots as resource pressure rises.
B020 now records the proposal and its limits: fixed arrays remain allocated,
transport/compression need reserved headroom, slow sockets backpressure upstream
admission, and reclaim follows actual last-use/reader/transport ownership.
Keep parent-anchor/progress reservations, cancellation and coherent publication;
no code, thresholds or storage-layout changes are authorized by this discussion.

Latest December30 direction: keep B261/B364/B365 deferred. Toby agrees today's
language reads well and sees no immediate reason to remove function colors;
add an optional inferred async inlay hint to B365's editor review. The next
conversation is whether the event-loop/processing model fits Goose well, not
an implementation request. Initial source review finds the single-owner task
model and owned saved frames align with Goose's storage/borrow rules. Review
CPU/blocking work on the loop, large fixed-frame copies, callback reentry and
worker isolation. The native C transport has one process-global state object;
multiple Goose workers cannot be assumed to get independent C FFI state merely
because Goose globals are isolated. Goose's experimental caller-owned coroutines
have explicit resume/no built-in scheduler, and are potential machinery to
assess later rather than proof our scheduler should be replaced. No concurrency
migration, coroutine backend or new native threading model is agreed.

December30 follow-up: Toby asks to keep inferred effects (B364) and existing
pending-argument startup (B261) in the deferred backlog. He proposes two shades
of the same function color to make async effects subtly inspectable, including
possible future inference. B365 records that optional compiler-owned semantic
cue under B312, with text/hover equivalents and no runtime pending recoloring.
No implementation or replacement of the current execution model is authorized.

Current discussion: Toby requests a pre-beta reconsideration of explicit
sync/async function colors versus a Go-like, ordinary-function authoring model
with runtime-managed suspension. He observes that signals fit the explicit
async model well. This is a design review; no removal of colors, scheduler
replacement, inference mode or implementation is authorized or agreed.
Earlier dated decisions below remain history and current behavior is unchanged.

Separate three choices: (1) keep explicit async declarations, (2) infer a
may-suspend effect for supported Gandr function bodies while retaining generated
frames/dataflow, or (3) introduce transparent suspension through ordinary calls,
with stackful scheduling or a whole-call-chain transformation. Removing the
keyword alone does not resolve ordinary Goose/C/FFI, callback, ownership or
higher-order contracts. Inference still has an internal effect boundary; it is
not equivalent to a general Go runtime.

Current evidence: async-compiler.md and examples/async/Parallel.gsx already
permit independent pending let bindings and resolved-argument synchronous
helpers without an await at every call. Function-boundary argument readiness
and early result publication remain the separate open topics in
async-function-boundaries.md; do not conflate them with colors. Go-style
blocking-looking sequential calls generally serialize unless work is started
concurrently, whereas Gandr currently overlaps independent reached async
initializers. A review must choose that ordering deliberately, including side
effects, flush atomicity and owner completion/cancellation.

Initial coordinator recommendation (proposal, not agreement): retain the
compiler-visible suspension/ownership boundary for now and compare the user
experience of explicit declarations against inferred effects before considering
a different runtime. Inference could reduce mechanical annotation propagation;
it does not by itself remove borrowed-value restrictions or establish better
LLM performance. Keep may-suspend information inspectable in diagnostics,
guides and public/foreign/callback contracts. Signals and Loading/Errored
semantics can sit above either scheduler; their existence does not logically
require explicit async function syntax.

Pinned Goose v2026.6 reference, Coroutines: experimental coro fn uses fixed-size
caller-owned frames, explicit resume and no scheduler/hidden allocation;
coroutine-to-coroutine calls propagate compatible yield/resume types. This is
potential implementation machinery to review, not a drop-in colorless runtime
or a newly qualified Gandr native/Wasm integration. Awesome Goose and Goose
Index were reconsulted (Index endpoint and goose-task source unavailable in
this pass); directory descriptions of caller-driven task scheduling do not
establish a compatible continuation/runtime replacement. No dependency adopted.

External references: Go runtime scheduler/stacks documentation
https://go.dev/src/runtime/HACKING and Effective Go goroutines
https://go.dev/doc/effective_go#goroutines. Browser transparent suspension is
possible with extra machinery; JSPI is an example, not a selected backend or a
claim that our current direct-Wasm toolchain supports it:
https://v8.dev/blog/jspi. Stackful concurrency does not inherently require GC;
Go's particular runtime and its managed stacks are one implementation choice.

Open decisions: is the desired improvement fewer annotations, uniform
higher-order/library functions, or fully blocking-looking sequential code?
Should independent declarations retain eager dataflow overlap? Where must
suspension remain visible as a stable contract? Evaluate one sequential flow,
one independent fan-out, one callback/borrow boundary, and one reactive signal
refresh on paper before authorizing a prototype or migration.


December21 current topic: the bounded B004/B099 portable-helper increment is
source-qualified, including owned values across waits and private-server
separation. [Contract](async-module-imports.md). B051's existing join/admission
API now has native/Wasm capacity and reverse-slot propagation evidence.
Supported joins form an acyclic graph by construction. The project has been
asked whether0.1 should verify this API and defer a new dynamic wait-edge
model, or design that model now; the answer is pending. No new dependency API
or broader deadlock guarantee is accepted by these proofs.

December21 source update: matched async-view owners now carry the accepted
cooperative yielding policy through browser timers and native adapters, with
native/Wasm, Chromium/Firefox and real HTTP evidence. Actions/server-function
owners remain gated. [Current contract](async-signals.md).
This increment is included in the qualified private SDK15/local-site checkpoint.

Current implementation decisions, December20: B004 cooperative scheduler yielding
and B050 bounded resource inspection are accepted. When compiler-owned async
work reaches its service budget, it must yield and continue on a later scheduler
turn, preserving locals and cancellation; finite long loops must not fail merely
for exceeding an iteration budget. The scheduler wake, native/browser re-entry,
fairness and cleanup are now qualified for standalone `--async` while/count
loops in SDK14. Matched async-view continuation adapters are now qualified in
source; action/server-function adapters remain pending. This is cooperative progress at generated continuation boundaries,
not preemption of arbitrary synchronous Goose helpers or native calls.

The optional `inspect` role in a typed resource contract is also accepted for
live-handle operations returning `i64` or `bool` without consuming the handle.
Repeated inspection through a live alias preserves the original cleanup rules.
General borrowing, cross-owner transfer and async cleanup/rollback remain open;
a scalar inspection does not introduce escaping borrowed values. Both bounded
slices pass combined source, installed SDK14 and local website qualification.
They are available in the source checkout and private SDK; no public release
or global installation was performed.

Earlier open discussion: [async dependencies across function boundaries](async-function-boundaries.md).
Toby asks whether function structure can be independent of the executable
dependency graph, by analogy with fine-grained component setup. Separate pending
argument readiness from early result publication while owned work continues.
Both are proposals; ordinary synchronous helpers still wait for their arguments
and async function completion still joins owned work. The earlier renderer-wait
proposal remains recorded below. The bounded B099 shared-module/helper source
increment is qualified, separate from this discussion.

December 16: Toby agrees to explore pending-argument scheduling first on explicit
async functions and favors emitting an additional implementation only for
functions whose actual call sites need it. Establish a meaningful dependency
overlap benefit and preserve predictable ordering before implementation; no
early-result/lifetime-rule change is agreed. Details and the current single-owner
thread versus native-worker distinction are in the linked discussion.

Created December 7, 2026. This document tracks our place, proposals, open questions and decisions. Discussion does not authorize implementation. Solid 2.0 remains the behavioral/API reference, Leptos informs Wasm engineering, and the compiler remains Goose-native.

For adopted versus deferred ideas, evidence to collect and future review checkpoints, maintain [Par adoption review](par-adoption-review.md). Decisions are provisional; reassess both whether selected features earn their cost and whether omitted features solve problems exposed by implementation.

Concrete design example: [component source and equivalent ordinary Gandr functions](component-stream-example.md). This is explanatory proposed code, not runnable output from the current compiler.

**Terminology clarification:** Goose memory regions/arenas are distinct from this component output model. Current prototype names are `ComponentInstance` for owned state, `OutputHandle` for its public identity, and `output(...)` for the generic factory. Earlier Region/region helper sketches below are historical names for component/output scopes, not memory allocators. The `regions` module/path and `/regions` demo URL remain for continuity.

Implementation planning: the example document's “Implementation readiness” section separates blocking contracts, proposed first-slice defaults and deferred work. This assessment does not start implementation; it proposes validating the explicit region helper before compiler lowering, then real native/browser I/O and streamed placement.

**Implementation update, December 7:** Toby subsequently authorized starting implementation. The first explicit-frame region runtime is now implemented as B054: [runtime contract](region-runtime.md), [81 checks](../../results/regions-checks.json), [sanitizers](../../results/regions-sanitizer-checks.json). All 464 regression checks pass. This supersedes “not implemented” statements only for the precise runtime/HTML packet interpretation subset documented there; proposed async authoring syntax, automatic GSX lowering, native streaming HTTP SSR, reactive replacement and compile-time resource/context contracts remain open. Progress reservations and I/O admission proved necessary in addition to output bounds. No responses.md entry was added because none was requested.
## Current position

**Implementation checkpoint, December 9:** Toby authorized continuing language implementation. B004's first scalar `--async` function profile now generates continuations over B003: independent/dependent calls, pure helpers, explicit await, if/short-circuit reachability and structured root completion. [Contract](async-compiler.md). It does not resolve the parked async recovery proposal, introduce shared work, or implement reactive/component async ownership. `extern async fn` is a provisional capability-binding form for this profile; provider/FFI/type contracts remain broader work. The saved design discussion below remains open.

**Implementation checkpoint, December 9, async signals:** [The bounded async-view profile](async-signals.md) now reuses those functions in one static scalar component owner: independent fan-out, dependent async signals through memos, held coherent refreshes, generation-safe cancellation/disposal and completed nonblocking SSR with no-refetch resumption. It conservatively restarts owned work and does not lower the general immediate output-handle/streaming model, dynamic children, sharing or the parked async recovery proposal. Source-only latest is available; pending snapshots/untrack, async-view latest and event flush scopes remain unsupported.

**Parked December 8 at Toby's request for B062 (js-framework-benchmark integration and website results). Its initial CPU integration is now complete; resume this discussion at the saved point on Toby's next request.** Resume at the typed async error/recovery proposal below: synchronous Goose exception-library vocabulary is agreed; async handler lifetime, callback failure contracts, error payloads and concurrent error selection remain unresolved. Do not interpret this pause as accepting the pending proposal.

December 8 current authoring topic: typed error/recovery after agreeing draft updates, their failure/nesting/early-return rules and synchronous callback props. Goose's exception-library shape is now the agreed starting point for synchronous recovery; framework payloads, callback error contracts and async handler lifetime remain open. The first keyed-rendering slice is implemented; drafts/callbacks/recovery in GSX remain queued. Design agreement does not authorize implementation.

**All eight topics have current/provisional decisions.** Current follow-up: component function result and ownership contracts. Explicit `async fn` for functions whose execution may suspend is accepted, with `-> T` naming the eventual successful value and generated task handles internal to ordinary dependency-based authoring. Components expose an immediate output handle while their producers can suspend; detailed function types and calling/producer-marking rules remain to specify. The component `from (...)` syntax direction is accepted; provider identity/structural typing and detailed async/resource/error contracts remain unresolved. This discussion has not implemented or authorized a broad runtime rewrite.

### December 8 resumption: async scheduling inside a function

After the website/tooling work, return to concrete authoring contracts before B004. The immediate discussion concerns **where automatic dependency waiting suspends progress**. Existing decisions already allow independent async `let` bindings, explicit awaited sequencing and structured completion. The straight-line scheduling sketch below remains a proposal; the branching and binding rules subsequently accepted are recorded separately. None of this authorizes implementation.

```goose
// Proposed async-capable function body, not supported compiler syntax yet.
let user = fetchUser(id);
let orders = fetchOrders(id);
let heading = displayName(user);
let total = orderTotal(orders);
return renderSummary(heading, total);
```

Propose that reaching an initializer with unresolved inputs registers its dependent continuation without stopping subsequent straight-line declarations. Thus `total` may compute when orders arrive even while `heading` still waits for user. The final consumer waits for both. This does not mean speculatively invoking calls before control flow reaches them, hoisting work across unresolved branches, running every statement as a separate microtask or reordering arbitrary side effects. Calls start in reached source order when ready; their completion order may differ. `await` retains its explicit sequencing-barrier role for the awaited operation. Explicit `async fn` marking is subsequently agreed below; exactly which other statements are barriers, detailed async types and error syntax remain open.

The purpose of the next discussion is to make this distinction concrete with examples before compiler lowering, not to reopen the eight high-level Par adoption decisions or start a separate application-specific async graph.

#### Branching and `let`/`var`: agreed December 8

Toby asked whether existing signal-system branching restrictions should guide us, and whether async locals should use Goose's `var` because their answers arrive later. After reviewing the findings, Toby accepted both directions: reactive branches follow their active dependencies, and one-shot async results retain `let`. Toby then also accepted that an unresolved ordinary `if` condition prevents execution progressing past it while already-started independent work continues. These are accepted design contracts, not implemented behavior.

- React's ordinary hooks must be called at the top level, outside conditions/loops and before conditional returns ([Rules of Hooks](https://react.dev/reference/rules/rules-of-hooks)). This is not a universal restriction on signals, and does not justify a blanket branching ban here.
- Current Solid components run once; JSX expressions and memo/effect compute functions track reads. An ordinary setup-body `if` selects once and will not switch on later signal changes ([reactivity](https://docs.solidjs.com/concepts/reactivity/)). Inside a tracked computation, conditional reads are legitimate. The historical Solid fine-grained guide explicitly demonstrates an early-return memo dropping inactive dependencies ([example](https://v1.solidjs.com/advanced-concepts/fine-grained-reactivity)); current [createMemo](https://docs.solidjs.com/reference/solid-js/reactivity/create-memo/) retains read-based tracking. Current [conditional UI controls](https://docs.solidjs.com/concepts/components-and-jsx/#conditional-content) additionally manage branch identity/lifetime; value selection alone does not implement component mounting/disposal.
- Agreed: keep ordinary one-shot control flow and explicitly reactive computations distinct. In a reactive conditional expression, track the condition and selected branch; adjust active dependencies when selection changes. If the selected branch is async, wait only for inputs actually needed by that branch. Do not start an unselected branch's fetch speculatively. Separately declared eager fetches may already be running; ignoring one in a conditional does not undo that start or automatically cancel shared work. Pure value derivations must not become arbitrary side-effect scheduling contexts. Exact owned UI branching syntax remains open.
- Agreed for one-shot async control flow: an unresolved condition must resolve before selecting a branch or progressing to statements after the `if`. Already-started independent work continues; authors can place independent async declarations before the `if` to start them together. No ambient tracking context should remain open across suspension: preserve the computation's tracking/ownership explicitly in compiler-generated continuations.
- Upstream Goose `let` forbids reassignment of the binding and permits delayed definite assignment exactly once; `var` permits reassignment ([pinned reference](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#let-var-and-const)). Under our proposed async extension, `let user = fetchUser(id)` denotes one eventual successful result. Pending readiness is runtime state, not a placeholder `User` that is later overwritten; consumers wait for initialization. This remains single assignment. Use `var` for later ordinary reassignment and `signal` for reactive state/derivations that can publish successive values. `let` does not imply deeply immutable contents. Native Goose does not already provide this automatic async-local syntax.

Implementation boundary: current GSX inference conservatively includes potential scalar dependencies; B184 now supplies active branch selection for one source-driven conditional async signal. General active-branch tracking (B006), general async locals (B004) and owned component branching (B007) remain pending. Agreement establishes their design direction, not a claim of support or authorization to implement them.

The accepted ordinary-`if` rule preserves control-flow reachability without speculative hoisting. It does not by itself specify joining every operation started in the selected body before leaving that body; selected-body sequencing, nested barriers and early-return interactions still need a precise contract.

#### Explicit suspension capability: agreed December 8

Toby accepted explicit `async fn` for functions that may suspend, with automatic dependency waiting inside them. Dependent expressions do not require an `await` at every use; explicit `await` retains its sequencing role. Suspension capability belongs in the function contract, rather than being inferred invisibly through arbitrary ordinary function calls. Detailed function/block type syntax and diagnostics remain to specify.

Keep the component distinction: invocation exposes an `OutputHandle` immediately; its owned producer may perform asynchronous work. Starting such a producer does not mean the handle-returning wrapper itself must suspend. Existing GSX `fn` syntax and illustrative `output(...)` trailing blocks still need a precise compiler rule for identifying the producer body and its async capability. This agreement neither makes all component calls wait for completion nor implements async lowering.

Toby also accepted that an async declaration's written result type describes its eventual successful value (`async fn ... -> T`), with `async` carrying the suspension capability. Keep generated `Task<T>` storage internal for ordinary dependency-based authoring: authors work with eventual `User`, `Orders` and `DashboardData` results rather than threading task handles through application helpers. This is not permission to read an unresolved result or a claim that a synchronous caller can obtain it immediately. A first-class task/handle API, higher-order function types and synchronous-call restrictions still need explicit contracts before implementation.

Agreed December 8: synchronous helpers continue to accept ready ordinary values. In an async-capable caller, a call such as `displayName(user)` waits at its invocation site for the eventual `user`, then calls the ordinary synchronous helper. Waiting belongs to the caller's generated continuation; the helper does not acquire async capability merely because its caller has an eventual argument. Distinguish this caller-side dependency waiting from a helper that itself starts/consumes async operations and needs an explicit async contract; component/generated-producer contexts remain a separate case to specify. This decision does not imply that synchronous helpers are pure or that arbitrary calls can be reordered.

Agreed December 8: a standalone synchronous statement (illustrated by the side effect `print(user.name)`) waits for its inputs and completes before progression to later statements. Already-started independent operations continue. Place independent async starts before that statement to overlap them. This preserves visible statement ordering while keeping automatic concurrency for reached async declarations. Exact treatment of effectful initializers, mutable locals/aliases and asynchronous expression statements still needs specification; no general purity inference or blanket effect reordering is assumed. This ordinary statement rule is distinct from the reactive `effect(...)` construct.

Next proposal for discussion, not accepted: ordinary mutable-local assignments preserve source order with earlier pending computations that read the same local. For `var multiplier = 2; let number = fetchNumber(); let scaled = number * multiplier; multiplier = 3;`, `scaled` must use 2 regardless of request timing. A conservative initial lowering delays the assignment until the earlier read has occurred; already-started I/O continues. Value capture could optimize proven-safe scalar cases later without changing the result. This is not a deep snapshot of referenced data or a complete alias/borrow contract; shared mutable contents and reads hidden inside helpers require separate analysis/restrictions. Do not turn ordinary `var` writes into signal invalidations.

#### Current direction: warn about mutable captures in reactive computations

Toby agrees with the reasoning about predictable one-shot evaluation but raised a separate concern: allowing ordinary mutable `var` inputs in a memo/derived signal is confusing when they change. The prior `let scaled` example is a one-shot computation, not a persistent reactive derivation. Its ordering proposal does not settle what a derivation may capture.

The initial recommendation was a compile error for externally captured nonreactive mutable locals. Toby counterproposed allowing the code with a warning. Current preferred proposal: warn by default rather than prohibit the capture. This replaces the suggested hard ban, is not implemented, and does not change runtime semantics: reading a `var` creates no reactive dependency; its writes do not trigger recomputation, and the computation can observe its changed value when a tracked input causes another evaluation. Prefer a `signal` when changes should invalidate dependents, or an explicit stable snapshot taken outside the derivation when the original value should remain fixed. Do not silently promote ordinary variables to signals or silently freeze them.

```goose
// Proposed diagnostic; var declarations are not supported by today's GSX parser.
var multiplier = 2;
signal count = 1;
signal scaled = count * multiplier; // warn: multiplier changes do not trigger updates

// Reactive alternative, already within the scalar declaration model:
signal factor = 2;
signal result = count * factor;

// Proposed ordinary-var snapshot alternative, for scalar values:
let fixedMultiplier = multiplier;
signal fixedResult = count * fixedMultiplier;
```

The warning concerns external mutable inputs, not temporary `var` accumulators created fresh within each evaluation. Identify captures through helper calls as analysis becomes available (B009); do not claim that direct identifier checks diagnose every hidden read. `let` is not deep immutability in Goose: an immutable binding to a mutable object is not a stable snapshot of its contents. Alias/ownership rules remain unresolved, and warning on `var` spelling alone does not solve mutable object access. Keep `untrack`'s current meaning (exclude dependency tracking, not freeze/copy); using it does not turn mutable data into a snapshot. Exact diagnostic wording, suppression and optional strict-warning policy remain to specify. Memory/lifetime violations still require separate correctness checks; a warning here only concerns reactive invalidation.

Current compiler evidence: GSX setup declarations accept `let`, `signal` and `effect`, not ordinary `var`; supported scalar `let` snapshots are read-only. General mutable-capture warnings, helper bodies/import analysis and richer reference types are not implemented. This is a diagnostic direction to settle before those features expand.

Goose immutability verification, December 8: with the pinned v2026.5 compiler, `let user = User { age: 20 }; user.age = 21; print(user.age);` runs and prints `21`. Replacing `user` as a whole is rejected (`cannot assign to let user`); changing the field through `const user` is rejected (`cannot assign through this path`). See [bindings](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#let-var-and-const) and [spec section 9.5](../../.tools/goose-v2026.5-linux-x64/docs/goose_spec.md#95-writability). The latter explicitly calls `const` shallow: reference/slice fields can still reach writable data according to their own types. Neither `let` binding syntax nor outer `const` alone proves an entire referenced object graph immutable. Future reactive diagnostics must account for mutable contents as well as mutable bindings. These native checks do not add richer GSX type support.

#### Object-signal granularity and proposed field writes

Toby asked to continue after the Goose immutability clarification. Next proposal, not accepted or implemented: for a first slice of owned by-value records, allow a source-signal field assignment in an event/action context to lower to a managed staged update of the signal root. For example, `signal user = User { age: 20 }; signal adult = user.age >= 18;` followed in an event by `user.age = 21;` would stage a write; committed reads stay unchanged until flush, then dependent values settle before DOM/effects. Derived records/props remain read-only. Ordinary `let user`/`var user` field mutations retain Goose semantics and do not become reactive.

Agreed December 8: whole-record dependency tracking for this initial slice. A changed source record can invalidate its readers even when they read different fields; memo equality can still suppress unchanged downstream values. Toby's acceptance explicitly concerned whole-object tracking; field-write/update-block syntax remains a proposal. Precise property tracking, collections, projections and identity-preserving stores remain B013 work, not a reason to claim the first slice has full store behavior. Object signals do not currently compile.

This syntax would be compiler-recognized update sugar, not permission to hand out writable aliases to committed signal storage. An escaping writable reference or mutation hidden in an arbitrary helper must not bypass staged publication; a first slice can reject unsupported aliases, with explicit managed draft/update boundaries to design for richer use. No deep copy of arbitrary reference graphs is implied. Exact record equality, supported field types and argument/capture ownership still need specification.

Reference check December 8: current Solid distinguishes whole-value signals from property-tracked stores, and store updates use explicit drafts with staged commits ([stores](https://docs.solidjs.com/concepts/stores/)). Its [migration guide](https://docs.solidjs.com/migration/from-solid-1/) replaces `createMutable`/`modifyMutable` with `createStore` draft setters and removes separate `produce` wrappers. The proposed Goose field syntax would adapt managed updates to our compiler/native assignment syntax; it is not the Solid API or an adoption of unrestricted mutable-store semantics. Whether to accept that sugar versus require an explicit update block remains the next design choice.

#### Agreed tracking progression; collection representation remains open

Toby requested arrays mapped into many child objects/components where updating one item notifies that item's consumers rather than every sibling. After the Leptos comparison, Toby agreed to the progression: whole-object tracking first, independent keyed-item tracking for collections, and finer field-level tracking later. An item can be one tracked object while the collection separately tracks membership/order and, where needed, length or index. This accepts the granularity direction, not a particular collection representation/API, update syntax or immediate implementation request.

Recommended model, not yet an accepted representation/API: a managed keyed collection owns stable per-item reactive cells and stable child scopes. Children subscribe to their item, rather than each reading an index of one monolithic array signal. An item edit updates its cell; insertion/removal changes structure and mounts/disposes only affected child scopes; reorder preserves keyed child identity while updating order/index readers. A keyed refresh reconciles incoming records with existing item identities, publishing changed records without rebuilding all child instances. Aggregate/filter/sort consumers that genuinely depend on changed data must still recompute; an item edit need not imply a structural change unless a derived view's membership/order changes.

Whole-array signals can remain a coarse whole-value option; ordinary array `map` does not automatically supply stable per-item reactivity, and keys alone preserve child identity without guaranteeing selective invalidation. Achieving the requested isolation requires per-item dependencies (or equivalent selective projections), not merely keyed rendering. Distinguish avoiding sibling notifications from reconciliation cost: comparing a full replacement array may still scan it even if only one item publishes a change.

Recommend explicit stable domain keys (for example `user.id`) for movable records, not array indexes or raw Goose memory addresses that can move on growth. Key scope, duplicate-key diagnostics, refresh equality, remove/reinsert lifetime, generation-safe item handles and admission/disposal remain to specify with B006/B007/B010/B013. Index-based positional lists can remain a distinct supported policy; they must not silently promise entity identity. Collection source syntax, whether behavior is selected by an explicit collection/store type or mapping construct, and draft update syntax remain open; no additional keyword is selected here.

Solid reference checked December 8: [stores](https://docs.solidjs.com/concepts/stores/) demonstrate selective nested-item updates; [lists](https://docs.solidjs.com/guides/lists/) distinguish preserving item identity from recreating new records on refetch. Our per-item whole-record granularity would be coarser than Solid's property tracking but meets the initial independent-row goal if ownership and keys are preserved. This does not adopt JavaScript proxies or promise full store/For compatibility.

#### Leptos tracking comparison: December 8 research

Toby recalled Leptos tracking individual values rather than whole objects. Its current APIs distinguish both models:

- An ordinary `RwSignal<User>` is one reactive unit. Selecting a field with `.with(|user| user.age)` does not create a separately tracked field. The [signal guide](https://book.leptos.dev/reactivity/working_with_signals.html) documents `.read()`, `.with()` and `.get()` as tracking the signal, and write/update/set as notifying its subscribers.
- `reactive_stores::Store<User>` plus `#[derive(Store)]` supplies separately tracked field paths. A field update notifies its ancestors/descendants, not sibling fields. Its implementation keeps plain data plus field-path triggers, rather than requiring each struct member to be wrapped in a signal. `Patch` supports replacement with notifications for changed fields. See the current [reactive_stores reference](https://docs.rs/reactive_stores/latest/reactive_stores/).
- The [complex collection chapter](https://book.leptos.dev/view/04b_iteration.html) contrasts nested signals, memoized selectors and keyed store fields. A selector over a coarse collection can suppress unchanged downstream results while still recomputing each selector. Keyed store access follows an item's key through reorder; keyed rendering alone does not make a plain field reactive.

Implication: Leptos supports the finer field/item behavior Toby remembers, through stores or explicit nested signals. Our agreed whole-record first slice is coarser within each item; independently reactive keyed items address sibling-row isolation, while path tracking remains B013 design work. A possible later compiler strategy is field-path dependency instrumentation over ordinary Goose records, but this research does not select that architecture or its public syntax. Goose ownership/alias rules, staged/held publication, movable collections and serialization still require our own contracts. Evidence is documentation/source-model review, not a local Leptos benchmark or Goose implementation test.

Decision after this comparison, December 8: retain whole-object tracking as the first implementation granularity, use independently reactive keyed items to isolate collection children, and plan finer field tracking as a later store capability. Preserve room for it in collection identity/ownership contracts without requiring it for the first object slice. No additional store keyword, per-item storage representation or field-write/update-block syntax is selected by this agreement. Next authoring question: how collection mapping declares stable keys and exposes live item values to children.

#### Proposed keyed GSX mapping: explicit selector and live item binding

Implementation authorization, December 8: Toby said “yes, do that” after this proposal. Implement the first bounded keyed `For` slice with the needed scalar-record/live-prop support. This accepts the proposed authoring shape and identity rules below; it does not authorize implementing all store/control-flow/async features. Track scope and verification under B010. The examples remain unsupported until compiler/runtime evidence is recorded.

Implementation update, December 8: the bounded first slice now compiles the proposed named-selector/child-block shape to native and Wasm. [Contract and limits](keyed-rendering.md), [runnable source](../../examples/reactivity/examples/KeyedUsers.gsx), [33 keyed checks](../../results/keyed-checks.json) and [seven native sanitizer cases](../../results/keyed-sanitizer-checks.json). Record/collection writes are whole-value assignments; the earlier direct field-write sugar remains unimplemented. Row ownership currently covers synchronous local state, bindings, events and print-effects, not async producers/task cancellation or general cleanup. The full regression suite passes. The proposal below remains the design history; implementation claims are limited by the current contract.

December 8 continuation, proposal only: start with a Solid-style `For` composition primitive rather than change ordinary Goose loops or turn every ordinary array map into a persistent component owner. Use an explicit named key selector and a Goose-style named block parameter in GSX child syntax:

```gsx
// Proposed Gandr/GSX. User objects, keyed rendering and child blocks do not compile yet.
fn userKey(user: User) -> i64 {
    return user.id;
}

// Fragment inside a component's returned markup:
<ul>
    <For each={users} keyed={userKey}>
        { user => <UserRow user={user} /> }
    </For>
</ul>
```

`users` denotes the live collection expression. `userKey` receives an ordinary resolved item and returns stable identity; it must be synchronous, deterministic and side-effect free for the supported mapping contract. The child block's `user` is a read-only live item binding, not a by-value snapshot of the original record or permission to mutate the collection. Its tracked reads, including reads forwarded through GSX props, subscribe to that item's current record. Local state inside `UserRow` belongs to the retained keyed child scope; an item edit updates consumers rather than rerunning the whole component setup or reseeding local state. An optional index binding would be live too, using bare reads, but its exact syntax remains open.

Proposed first identity policy: require explicit selectors for movable record lists; keys are unique within that `For` instance, duplicates are diagnosed (at compile time when provable, otherwise at runtime) rather than silently merged. Same key across refresh/reorder retains the child and updates its item cell. A changed key is removal plus insertion. Removal disposes the child scope and exclusively owned work; a later insertion with the same key gets a new generation, preventing stale async completions from targeting it. Cross-list/global identity and retained offscreen rows are not selected by this policy.

The child producer is specialized and its live values stored in owned frames: upstream Goose's compile-time function/block arguments do not imply escaping runtime closures are allowed. A stable key selects identity, not execution parallelism or publication order. Eligible child work still follows bounded eager-start and output placement rules already discussed. Collection representation/update API, equality-based publication, live callback typing, mutation rights and resource limits remain unresolved; rendering syntax alone cannot deliver per-item isolation when every child still subscribes to a coarse parent array.

Reference check: current [Solid 2 For](https://docs.solidjs.com/reference/solid-js/components-jsx/for/) accepts a selector through `keyed` and supplies item/index accessors in that mode. Gandr would replace accessor calls with compiler-managed bare live bindings. The named key function follows pinned [Goose function-value rules](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#function-values), avoiding a second inline callback notation for the selector. This is a proposed adaptation, not full compatibility or accepted syntax. Ordinary one-shot transforms and the earlier async pipeline/mapping discussion remain distinct from persistent keyed child ownership.

#### Owner-controlled draft updates: authoring direction agreed December 8

Toby asked to continue after the first keyed implementation, then approved one explicit `update(source) { draft => ... }` operation for writable record/collection signals using Goose trailing-block syntax. The syntax and core draft semantics below are accepted authoring directions, queued under B013; this approval does not start implementation. `update` is an operation rather than an additional declaration keyword. Earlier direct field-assignment sugar remains an unselected alternative. Whole-value assignment remains useful for replacement/server results, while existing scalar assignment syntax is unchanged.

```goose
// Agreed Gandr direction inside an event/owner action; not supported by today's compiler.
update(users) { draft =>
    for &user in draft {
        if user.id == selectedId {
            user.age += 1;
        }
    }
}

// Same operation on one writable record signal:
update(user) { draft =>
    draft.age += 1;
    draft.enabled = true;
}
```

Agreed core semantics, with implementation details still to specify:

Terminology clarification agreed December 8: a draft is the update block's temporary editable working value. `draft` is an ordinary parameter name, not a keyword; `editableUser` means the same thing. Start from the source's latest queued value, let ordinary synchronous Goose code edit that working value, then validate/stage the completed result. Other readers of the source continue to see committed state until flush publishes it. A temporary value copy is a possible implementation for the initial flat records; this does not select deep copying of arbitrary reference graphs. This clarification does not settle the separate failure/recovery or nested-update proposals below.

- The target is a writable source owned by the caller; read-only props and derived signals cannot be updated. The draft supplies scoped mutation authority over that source's data, rather than exposing mutable committed storage. `For` children remain read-only consumers; owner-provided action/callback APIs still require B011 contracts.
- Seed the draft from that source's latest queued value, or committed value when none is queued. Reads/writes through `draft` observe its current edits; reads through the ordinary source name retain committed-read semantics. Consecutive updates accumulate. Normal completion validates then stages one result; publication/reconciliation still occurs at the ordinary flush boundary. An update block is not an implicit flush.
- Mutations use ordinary synchronous Goose control flow and helpers where supported. `for &user in draft` is Goose's reference iteration form; ordinary by-value fixed-record loop bindings cannot be mutated ([iteration reference](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#loops)). Do not reinterpret ordinary loops as concurrent scheduling constructs.
- The block must not suspend or let its draft/reference escape. Fetch/wait outside it, then perform the brief local update. For the first implementation, scope is owned scalar records/record arrays, not arbitrary reference graphs or hidden foreign mutations. Helper/alias checking and effect restrictions must be explicit before extending that boundary.
- At commit, reuse keyed reconciliation to publish only changed item records and any actual structure/order changes; field tracking remains a later capability. This authoring form does not itself make reconciliation constant-time or require cloning an entire reference graph. Storage/copy strategy is an implementation choice under the ownership/publication contract.

Failure/nesting direction agreed December 8: each draft is all-or-nothing with respect to staging its target. Validate the completed draft before installing a pending value, including capacity and unique-key checks. Failed validation discards that draft and preserves the target's prior queued/committed state. Earlier successful updates and other already-queued source writes remain available for the ordinary flush. Validation failure propagates through the shared failure/recovery model; without recovery the caller's normal continuation past the failed operation does not run. Exact typed error/recovery syntax and detailed early-return behavior remain open. These are design decisions, not implemented draft support.

Concrete accepted failure behavior, not implemented:

```goose
// Agreed validation direction, assuming at least two records; not implemented.
update(users) { draft =>
    draft[0].age = 21;
    draft[1].id = draft[0].id; // duplicate final key: reject the completed draft
}
```

Neither edit from this invalid draft would stage. Earlier successful updates would remain queued. Propagate the validation failure through the shared typed-failure/recovery direction (B052), rather than introduce a separate silent-failure API. Without local handling, caller execution would leave the failed operation and subsequent statements on that path would not run; exact error types and recovery syntax remain open. Initial validation should reject invalid final state, not every transient intermediate edit: changes within one draft may temporarily conflict if the completed draft is valid.

Agreed initial nesting restriction: forbid nested reactive `update` calls; the body mutates only its supplied draft, with no writes/flushes to other signal sources. Ordinary synchronous helpers can accept references into that draft under the same nonescape/effect rules; detailed helper analysis remains to implement. This preserves composition through functions without an inner update staging changes that an outer stale working copy could overwrite. Put updates to independent sources in separate sibling calls; their normal publication still batches at flush. Multi-target transactional validation and nested savepoints are unselected features, not implied by batching. External-effect restrictions beyond this source-mutation boundary remain to specify; no external rollback is promised.

Early-return direction agreed December 8: `return` inside the trailing update block retains Goose's lexical meaning and exits the enclosing named function, discarding the unfinished draft. Earlier completed updates remain queued. Use ordinary conditional control flow to skip edits while still reaching normal block completion. Do not silently reinterpret `return` as callback-local completion. This does not make fatal abort/bounds/assert failures recoverable or roll back external effects. Detailed `return ... from` target handling, return-from-helper distinctions and GSX event-entry function boundaries still require compiler contracts; a return cannot target an already-completed component constructor. Event completion/unwinding must retain scheduling for previously queued valid writes.

B013 must reconcile the accepted operation-level policy with the existing bounded prototype: B010 currently restores the pre-event write queue when a whole-array edit has duplicate keys. Whole-value replacements and draft updates should use a coherent failure policy when this lands; do not silently leave two inconsistent rollback boundaries or describe the target policy as current behavior.

Reference verified December 8: [Solid 2 stores](https://docs.solidjs.com/concepts/stores/#update-with-a-draft) use scoped draft setters and staged writes; the [migration guide](https://docs.solidjs.com/migration/from-solid-1/#convert-stores-to-draft-setters) removes standalone `produce` wrappers and `createMutable` in favor of draft updates. Our accepted `update` name/source argument/trailing block adapts that direction to Goose; runtime storage/copying remains to implement. This agreement does not add a separate `store` keyword, implement B013 or supersede the accepted whole-record/per-item-first granularity. The accepted failure/nesting/early-return policy is our design decision, not behavior established by these source references. Next discussion: callback props that let read-only children request owner updates.

#### Typed callbacks from children to the owner: direction agreed December 8

December 8 continuation after the early-return agreement: Toby approved ordinary typed callback props for requesting owner-controlled changes, using Goose-style generic function parameters supplied by GSX attributes. The child reads its live item and calls an operation supplied by the parent; the parent retains the collection and performs `update(...)`. Callback invocation is an event/action operation, not a reactive derivation or automatic subscription. The synchronous authoring/ownership direction is agreed; implementation remains queued under B011.

```gsx
// Agreed callback/component direction; not implemented by the current GSX compiler.
fn UserRow<onBirthday: fn(i64)>(user: User) {
    return (
        <li>
            <span>Age: {user.age}</span>
            <button onClick={() => onBirthday(user.id)}>Birthday</button>
        </li>
    );
}

// Declared within the owning component; proposed helper/draft support:
fn birthday(id: i64) {
    update(users) { draft =>
        for &user in draft {
            if user.id == id { user.age += 1; }
        }
    }
}

// Inside that owner's keyed row construction:
<UserRow user={user} onBirthday={birthday} />
```

The angle-bracket function argument follows Goose's compile-time function-value model; the GSX attribute supplies that argument during specialization. Lowercase generic function parameter names are supported upstream: a native test of `fn row<onBirthday: fn(i64)>(id: i64)` with an immediately invoked nested function captured a local counter and printed `21`. This verifies ordinary synchronous generic invocation only. It does not establish deferred/escaping Goose closures or implemented GSX callback support.

Agreed direction: specialize the known handler and retain its captured values in the owner's generated state, with generation-checked references to that state. Bind the callback to the correct parent instance, not just a function name; keep the caller row's existing generation guard too. Read `user.id` when the event runs. Removal invalidates stale row entry, and disposed owner state must never be reached through a retained handler. Reordering or same-key refresh should not recreate the child merely because it has a callback prop. Callbacks can be forwarded through other typed components without exposing writable item props. No runtime function-pointer/closure object representation is selected by this source notation.

Start the example with synchronous callbacks (`fn(i64)`); async callback effect types, owned task lifetime, error types, optional/dynamic callbacks and general capture analysis remain open. A callback must not bypass draft ownership or suspension restrictions by hiding forbidden work in a helper. Ordinary callback type checking is not a security boundary. Names beginning with `on` are convention; the declared function contract determines callback behavior.

Reference: current [Solid component example](https://docs.solidjs.com/concepts/components-and-jsx/#try-it-remove-a-line-from-the-cart) likewise has a child call a supplied owner function to edit shared state. The source syntax here deliberately uses [Goose compile-time function parameters](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#function-values), with compiler-owned context still required for deferred events. The direction is accepted under B011; a concrete callback ABI, async/error contracts and implementation authorization remain separate.

#### Goose's typed recovery vocabulary: synchronous starting point agreed December 8

December 8 continuation: Toby approved the existing `exception::throw(error)` and `exception::try<E>(body) { error => ... }` library shape as the starting point for synchronous recovery, after clarifying that it is one supported Goose library idiom, not a built-in exception mechanism or mandatory error convention. Ordinary error return values remain Goose features. This accepts a vocabulary/direction for draft and owner-callback recovery, not a new framework error type or async handler ABI. Integration with GSX signal/update/event lowering is queued and not implemented.

```goose
// Actual upstream Goose syntax. UpdateError here is an example application type.
import exception;
struct UpdateError { code: i64 }

fn makeChange() {
    exception::throw(UpdateError { code: 1 });
}

fn handleEvent() {
    exception::try<UpdateError>(makeChange) { error =>
        print("update failed: ", error.code);
    }
    print("continued");
}
```

The working native/Wasm test wraps `handleEvent`'s body in `main`, prints `update failed: 1` then `continued`, and fails native checking if `makeChange()` is called without an enclosing handler. Both the pinned native compiler and Wasm compiler/runtime were exercised; this is synchronous exception-library evidence, not GSX draft or async exception support.

Goose's [error reference](../../.tools/goose-v2026.5-linux-x64/docs/reference.md#20-long-distance-return-and-errors) and [exception module](../../.tools/goose-v2026.5-linux-x64/docs/stdlib.md#exception) establish the mechanism: `throw` is implemented with checked `return ... from handler`; intermediate functions retain ordinary signatures; one trailing block means at least one callback is named; body results are discarded. Error payloads are owned typed values, and every throw path must reach a compatible handler. Runtime abort/assert/bounds failures remain uncatchable. The two-argument generic overload can intentionally discard errors; do not accidentally use it as an implicit unhandled-error policy.

Agreed integration direction: a failed completed draft reports a typed validation error through the same recovery vocabulary, after discarding that draft and preserving earlier queued work. A parent callback can handle locally or propagate to an explicit enclosing event/recovery boundary. Exact framework error payloads, callback error contracts, unhandled event destination and recovery-as-an-expression still need design. Do not imply that the existing void-returning `try` already provides a fallback-valued async expression.

For async computations, retain the accepted authoring goal of automatic typed failure propagation, but represent handler identity, error storage and scope lifetime in owned continuation state. A later completion cannot unwind a C stack or use a handler that has already returned/disposed. Cancellation and fatal runtime errors remain distinct, and task-result ownership/adapters must bridge B003's current structured Error envelope to any richer typed payload contract. Whether to keep this exact `try` shape across suspension and how async-capable body/catch types are expressed remain open. No separate `throws` syntax or async handler ABI is selected here.

The naming/one-trailing-block tradeoff should be evaluated on a real update handler before adding shorthand: the existing Goose idiom is a starting point, and examples should remain concise enough for the project's LLM-authoring goal. This agreement is recorded under B052/B013/B011 without starting implementation.

#### Current proposal: async recovery scope owns its pending work

December 8 continuation after the synchronous recovery vocabulary was accepted. Next proposal: an async-capable recovery operation remains active until its body and its exclusively owned child computations reach a terminal outcome. Merely starting requests does not end the handler's lifetime. This follows the accepted structured function-completion direction but still needs async handler/type/lowering contracts; neither the native exception library nor current GSX implements it.

```goose
// Proposed async extension; not supported compiler input.
async fn openDashboard(id: i64) {
    async fn load() {
        let user = fetchUser(id);
        let orders = fetchOrders(id);
        showDashboard(user, orders);
    }

    await exception::try<LoadError>(load) { error =>
        showLoadError(error);
    }
}
```

`LoadError` is an illustrative error contract, not an implemented type. An async-capable overload/adapter of `try` is proposed; the ordinary synchronous Goose function cannot accept this example unchanged. The outer function explicitly permits suspension, and `await` sequences progress past recovery. Nested captures and async body/catch function types remain to specify. The successful body result is unused here, matching the existing void-oriented recovery form; fallback-valued recovery remains a separate question.

Recommended semantics, not accepted yet:

- Eligible independent calls in `load` overlap as already agreed, with downstream calls waiting for their own dependencies. A failed initializer/body path stops its dependent continuation; unconsumed owned operations still count toward structured completion.
- On success, complete recovery only after the body and owned children succeed. On an unhandled body/owned-child failure, stop admission to that failed scope, request cancellation of remaining exclusively owned work, and invoke recovery once safe logical teardown is established. Shared work with other owners/consumers stays alive. This is a higher-level owning-scope policy, not a change to B003's default noncancelling fail-fast join.
- Handler identity, captures, typed failure storage and owner generation live in continuation state, not an ambient C-stack handler or a tracking context kept open across await. Disposal invalidates normal/catch publication; a late completion cannot call a departed handler. Exact catch ownership and propagation from a failing catch remain to specify.
- Logical cancellation/settling is distinct from physical I/O termination. An adapter may retain its own storage until an uncancellable operation returns; it must not retain a dangling reference into reclaimed Goose state. Safe cleanup and adapter ownership must be established before retiring frames. No OS thread blocks while the recovery scope waits, and failure does not undo an external side effect already performed.

This proposal connects B003 task outcomes, B004 compiler continuations, B007 scope lifetime and B052 typed recovery. Primary-error selection under concurrent failures, cleanup failures, async catches, root/unhandled event policy and exact public signatures remain open; no extra cancellation or aggregate-error API is selected here. The initial implementation can exercise exclusively owned tasks first while preserving the accepted shared-work boundary, rather than building deferred caching/sharing machinery as a prerequisite.

For each topic, examine the problem, a concrete authoring example, compiler/runtime requirements, restrictions and tradeoffs, then record whether to adopt fully, adopt partially, defer or reject. Record accepted implementation work in the burndown separately.

## 1. Automatic async dependencies

**Status:** Provisionally agreed; revisit if implementation complexity warrants changes.

Question: should consuming an eventual result automatically suspend a computation, allowing independent work to start without explicit joins?

Illustrative target GSX, not implemented async syntax:

```goose
signal user = fetchUser(userId);
signal orders = fetchOrders(userId);
signal summary = summarize(user, orders);
```

Existing intent: independent requests can run concurrently; a dependent computation waits for its inputs; async functions are ordinary user-defined functions, not special fetch names. Signals can invalidate and restart work over time, which adds lifecycle/publication semantics beyond one-shot tasks. B003 supplies typed task foundations; B004 compiler integration remains pending.

Proposals to examine:

- Automatic suspension when a reactive computation consumes an unresolved input, with explicit async capability in function types/declarations if needed.
- Start independent work before waiting; do not assume automatic suspension alone prevents waterfalls inside ordinary function bodies.
- Preserve specified side-effect ordering. Dependency analysis alone is insufficient to reorder arbitrary effectful calls safely.
- Let synchronous computations stay synchronous when inputs are available; an async operation does not necessarily imply an OS thread.

Open questions:

- Does automatic waiting apply only to reactive declarations, or also inside general function bodies?
- Explicit `async fn` and optional sequencing `await` are agreed; what are the exact async function/block types and synchronous-call restrictions?
- How do independent starts and dependent consumption work across function boundaries?
- What invalidation cancels or restarts work, and when may results publish together?
- How are repeated use, failure, cancellation and concurrency bounds expressed? Discuss lifecycle/error details under topics 3 and 6.

### Direction agreed so far

Toby revised the initial sequential-`let` interpretation: independent async `let` bindings should dispatch concurrently, with dependency-driven suspension where their resolved values are consumed. `let` versus `signal` distinguishes one-time evaluation from ongoing reactive invalidation, not sequential versus concurrent execution. This is an accepted authoring direction, not implemented async lowering or a complete effect/order specification.

Example intent: `let user = fetchUser(id); let orders = fetchOrders(id); return Dashboard(user, orders);` starts both independent operations and joins their results at construction. A dependent call such as `fetchOrders(user.id)` waits for `user`, but unrelated work remains runnable. Automatic waiting suspends a task/continuation rather than blocking an OS thread. A full-function entry barrier is not implied; work may start only once control flow reaches it and required inputs are available.

Toby also agreed to retain `await` as an explicit sequencing barrier: `await saveSettings(settings); let refreshed = loadSettings();` finishes the save before proceeding past that statement. Merely consuming an eventual value does not require explicit await syntax. The scope/ordering behavior of barriers in nested control flow still needs specification.

A function must join unfinished child operations before completing unless ownership is explicitly transferred. In particular, a discarded result does not silently abandon an async operation. Success cannot be reported while owned child work remains unfinished. Failure, sibling cancellation and ownership-transfer syntax remain for topics 3 and 6. This function-exit rule must not be interpreted as requiring a long-lived component to finish all future reactive work before rendering.

Explicit `async fn` marking and eventual-value return annotations (`-> T`) are agreed December 8. Still unresolved: detailed async function/call types; error/cancellation semantics for overlapping work; and how far dependency scheduling extends across arbitrary statements/control flow beyond the accepted ordinary-`if` condition barrier. “No value dependency” does not prove two external operations commute. Do not infer blanket reordering/speculative execution from this direction.

**Decision:** Provisionally adopt independent async local bindings, automatic dependency waits, explicit `async fn`, explicit `await` sequencing and structured function completion. B004 compiler lowering is not implemented; detailed semantics remain open.

## 2. Progressive pipelines and streams

**Status:** Provisional direction recorded; moving to topic 3. Explore incremental map/filter/merge, input order versus completion order, bounded concurrency and backpressure. Distinguish tasks, signals and event occurrences. Connect to existing B047/B048 stream work. Exact processing syntax, activation, sharing and buffering contracts remain open.

### Current focus: one file, chunk by chunk

Toby requested grounding stream design in a single I/O-bound download before expanding to streams of files. Examine receiving bytes progressively, processing each chunk and writing to the filesystem. Illustrative model: `response.body` is an asynchronous byte-chunk source, `for await chunk in response.body` consumes chunks, `let processed = transform(chunk)` computes output, and `await output.write(processed)` completes that write before advancing the loop. Names, syntax and concrete types remain proposals, not implemented APIs.

Baseline proposal: sequential loop iterations with automatic waiting for item availability; processing/write dependencies within each iteration; explicit awaited write as backpressure before requesting the next item. No whole-file collection, per-chunk parallelism or arbitrary async-loop iteration overlap is implied. Runtime/network/OS buffers remain bounded separately; this does not eliminate all buffering. An async source may already have available data, so async iteration need not suspend on every step.

Questions to resolve: pull versus push semantics; owned chunks versus borrowed/reusable buffers and their validity across suspension; partial-write handling in a high-level write contract; finalization/flush versus durable sync; cleanup on break/error/cancellation; and stateful transformations whose records or codec state cross chunk boundaries. Transport chunks are arbitrary byte boundaries, not necessarily complete UTF-8 characters or records. Keep the first example simple, then extend to multiple files once these semantics are understood.

Toby's clarification: a stream should be a first-class/top-level language concept distinct from a signal. Signals maintain a current value and invalidate dependents; streams deliver successive elements for processing. Producer/consumer syntax and types must make whole-value versus chunk processing explicit. Dart's `async*`/`yield*` is a relevant reference ([generators](https://dart.dev/language/functions#generators), [creating streams](https://dart.dev/libraries/async/creating-streams)). Dart `async*` produces a Stream, `yield` emits an element, and `yield*` forwards another stream's events.

Clarification: `let` binds a value and dependency waiting resolves an eventual value; it must not implicitly drain a `Stream<T>` into a collection or invoke an ordinary scalar function per element. Return/parameter types distinguish an eventual whole `Bytes` result from `Stream<Bytes>` and a `Bytes` chunk. Explore a `stream func ... -> Stream<Bytes>` declaration with `yield`, plus explicit async iteration inside stream transformations. This syntax is illustrative, not selected. Whole-stream transforms accept/return `Stream<T>`; chunk transforms accept an element type. Per-element application needs an explicit loop/operator or separately specified lifting syntax. Do not infer it merely because a stream is passed to an ordinary function.

Initial proposal, not accepted: keep normal collections distinct from progressive streams, and expose explicit bounded concurrent mapping as a library operation. Assess whole-result collection versus consuming items as they finish. Make ordering deliberate: preserving input order may buffer completed later items behind a slow earlier item; completion order can deliver results sooner. Avoid making plain `map` unexpectedly launch unbounded external work. Exact syntax and defaults are undecided.

Toby sees progressive bounded pipelines as potentially foundational across backend processing and server-to-client streaming. Both input-order and completion-order delivery should be available, with syntax making the choice clear. This is a requirement/direction, not acceptance of one universal stream representation or replacement of signal semantics.

Candidate syntax for discussion: `urls.mapConcurrent(8, Order.Input, download)` versus `urls.mapConcurrent(8, Order.Completion, download)`. These are illustrative library signatures, not verified Goose syntax or a final API. An alternative is distinct names such as `mapConcurrentOrdered` and `mapConcurrentAsReady`. Both modes run work concurrently; ordering governs delivery, not serial execution or external side-effect ordering. Completion-order ties have no promised stable order. Whether to require an explicit order argument or provide a default remains undecided.

Important design work remains: bound buffering/admission as well as active operations, since a slow early item plus input ordering can otherwise accumulate completed results. Progressive delivery versus collection of the final result is a separate choice from ordering. Network framing, transport flow control and cancellation across server/browser boundaries need their own engineering; a pipeline API alone does not provide those guarantees.

Toby provisionally prefers an explicit order argument, but questions placing concurrency on collection methods rather than on `for` syntax. Explore a language-level concurrent iteration construct as an alternative; no loop syntax has been selected. Preference: method lookup/definitions should belong to developer-definable types or interfaces, without compiler-special treatment of names such as `mapConcurrent`/`collect`. The compiler may still implement language-level suspension/iteration protocols.

Latest steering: Toby questions concurrent `for` because it may obscure ordinary iteration ordering. Explore separating iteration from execution coordination: a bounded, scoped task group/executor receives submitted operations; the ordinary loop traverses inputs in order while up to N submitted operations remain active. This supersedes any suggestion that concurrent-loop syntax was selected. An illustrative `group.submit { ... }` must defer invocation into group ownership; passing an eagerly evaluated async call must not accidentally start work before capacity admission. Submission/admission may suspend when capacity is full, without joining already admitted work one at a time. Names/syntax and the producer/consumer protocol remain undecided.

Current discussion moves loops aside and returns to **mapping** for input/output pairing. Explore applying task-group execution policy to a map, rather than modifying `for`: illustrative `let group = taskGroup(limit: 8); let results = group.map(files, Order.Completion, processFile);`. The group owns admission/concurrency/lifecycle; mapping applies a function to each admitted input; order governs result delivery. With an input sequence of FileRequest and an async handler producing FileResult, the output is a progressive `Stream<FileResult>`, not an automatically collected list. `processFile` remains independently defined and can itself consume a byte-chunk stream sequentially. This shape is a proposal, not accepted syntax. Whether the group limit is shared across multiple maps, activation timing, error/result pairing, buffering limits and result-consumer cancellation still require decisions. Keep general `submit` APIs and loop syntax out of the immediate mapping discussion.

Verified December 7: pinned Goose supports passing named functions as compile-time generic function arguments (`fn apply<F: fn(i64)>(value: i64) -> i64 { return F(value); }`, called as `apply(21, double)`). A local compile/run printed 42. Reference: installed `docs/reference.md`, “Function values.” These function values cannot be stored, returned or placed in runtime data; there are no runtime closure objects/function pointers. Thus `processFile` can be a compile-time specialization parameter, but deferred async execution requires generated task/continuation frames owning inputs and live state, not storing a Goose function value in a runtime task queue. General async/stream lowering remains unimplemented.

### Compiled map pipelines / per-item continuation frames

Current syntax candidate: reuse Goose's trailing function block, e.g. `let results = process(inputs, 8, Order.Input) { item => let intermediate = b(item); c(intermediate) };`, or pass a named function. This avoids inventing a separate chain/block language while placing execution policy at the call. The API and async lowering are proposed, not implemented. Goose trailing-block `return` exits the enclosing named function, so use a final expression for the block result; asynchronous nonlocal return/captures need restrictions or specified lowering rather than silently inheriting synchronous behavior.

Toby asks whether this form preserves per-item continuation progress without barriers between map stages. Yes as a compiler design: lower each async-capable block into resumable frames, move a particular item from b to c as soon as its own dependency is ready, and apply input ordering only to publication rather than creating a global b-then-c barrier. Independent operations inside the block can overlap under topic 1's dependency semantics; dependent operations cannot. Pure synchronous steps may execute directly in the same scheduler turn; no task/microtask per source line is required. Limits remain scope-owned and bounded; CPU multicore execution, mutable shared captures and arbitrarily parallelizing side effects are separate decisions. This capability is not supplied by upstream Goose's synchronous trailing blocks alone.

### Components as scoped concurrent composition

Follow-up after the eight-topic review: Toby proposes treating a component as a specialized async-capable function, sharing ordinary function dependency/continuation lowering rather than a separate execution language. Recommended interpretation: components construct a scoped renderable value that may contain unresolved child computations/reactive bindings; they do not necessarily return a fully resolved subtree or a completed HTML string. Async capability need not force suspension, queueing or allocation for a synchronous component. Returning/publishing the shell must preserve ownership of live child work in the mounted render scope; define this transfer explicitly instead of violating the normal function completion/join rule. `let` is one-time evaluation, `signal` creates continuing reactivity; async setup does not imply rerunning the entire component on every update. Plain task, stream and component remain distinct result/lifetime contracts atop shared machinery. Exact result type, implicit versus explicit async marking and callable-component semantics remain open; this follow-up is a proposal, not new implemented syntax.

Comparison correction: React supports async Server Components ([official docs](https://react.dev/reference/rsc/server-components)); Solid 2.0 explicitly supports async computations with Promises/AsyncIterables ([repository overview](https://github.com/solidjs/solid/blob/main/README.md)). Do not frame our design as async versus universally synchronous React/Solid. The proposed distinction is integrated language-level dependency scheduling plus component ownership/reactivity/publication semantics.

Next contract proposal: construction/initialization and owned rendered lifetime are distinct. A component invocation produces a renderable handle/region (name and ABI undecided) whose scope owns its pending setup, child instances and signal bindings. Parent markup can contain child regions before their content resolves; concrete scalar consumers still wait for their actual inputs. Once an instantiated child has sufficient inputs to start, unrelated parent work should not hold it back. Returning a renderable transfers its live scope to the caller/render owner rather than abandoning tasks or waiting for all future reactive work. Ordinary non-rendering functions retain their join-on-completion rule unless ownership explicitly transfers. Scope activation timing (eager invocation versus mount), unmounted handle disposal, cloning/multiple mounts, and whether direct function calls equal GSX component instantiation still need explicit contracts. No new render-handle implementation or syntax selected.

Toby clarifies that component output should be understood generically as a tree/composition of typed objects/nodes interpreted through a renderer interface, not necessarily HTML or HTML-specific regions. A composition containing only user-defined components might be meaningful in a non-HTML execution context. Explore a renderer-neutral node/composition contract with deferred children, reactive bindings and owned scopes; HTML SSR and browser DOM are target-specific interpretations. Exact node interfaces, result type, renderer capabilities, structural versus graph semantics and activation are still open. Do not assume this mandates a runtime heap object per node, a React-style virtual DOM/diff loop, whole-tree readiness or a general multi-platform framework: typed structures may lower to specialized native/Wasm state and direct output operations. Lowercase intrinsic tags, when present, require an explicitly defined target meaning; user-defined components may ultimately construct HTML intrinsics or another domain's nodes. Structural children/ownership and shared data dependency edges remain distinct. Shared execution does not mean a generic executor may reorder arbitrary side-effecting child nodes without specified composition semantics.

Current exploration: could component output itself be a progressive sequence of nodes, recursively containing child sequences? A conceptual model is `Fragment = Stream<Node>` with `Node` variants for target intrinsics/text, scoped component output and reactive regions; element children/component output may contain Fragments. These are illustrative types, not selected ABI/syntax. This permits streams within a tree, but does not imply that a bare `Stream<Stream<T>>` adequately represents element nesting, placement identity or scope ownership. A renderer/interpreter consumes ready structure, discovers/registers child outputs and schedules them independently; serially flattening each child to completion before visiting the next would reintroduce waterfalls. Keep sibling positions/identity and budgeted publication even if readiness is unordered. Dynamic structure cannot be scheduled before it is discovered, and pending data needed to choose that structure is a genuine dependency.

Still to decide: whether every component returns a stream or a common composition type supports immediate fragments, one eventual subtree and incremental child sequences; whether emissions append children, replace a region or represent another operation; signal-driven replacement remains distinct from append-only stream elements and would require explicit region operations/ownership. Avoid producing the same tree twice (initial full object tree plus streamed copy) without evidence. HTML serialization is a downstream byte stream with its own framing, not the same type as renderer-neutral node output. Nested streams remain an exploratory representation, not an adoption decision.

**User clarification — eager invocation, not consumption-triggered fan-out:** invoke all presently reachable component children with sufficient inputs immediately, starting their owned work and obtaining their output stream handles. Recursively created children likewise start when invoked; streams carry the node's own output and/or structured references to already-started child output streams. The dispatcher consumes/coordinates these outputs but must not invoke a child a second time or delay initial sibling starts merely by consuming another stream first. This supersedes earlier lazy-consumption activation suggestions for component output. The earlier single-file source/pipeline activation discussion remains distinct and undecided.

Preserve structural metadata around nested streams (parent/slot identity, element nesting, scope ownership) so ready results can be observed out of order and published according to renderer policy. Descendants requiring unresolved inputs or not-yet-known control flow cannot start before those dependencies are satisfied. Logical eager start does not waive bounded infrastructure admission: an invoked computation may be awaiting I/O capacity while unrelated runnable work progresses. Reading remains relevant to flow control/output delivery, not initial activation. Specify bounded producer buffering/suspension and retention of initial output until a consumer attaches; eager output must not be silently dropped or retained without limits. Stream append/update semantics, final type and ABI, and reactive lifetime completion remain open. This is the user's clarified target model, not an implemented stream abstraction.

Latest issue: if the only observable object arrives inside a component's pending output stream, the renderer lacks an immediate object/position on which to emit a timed fallback/hole. Proposed solution, not selected ABI: instantiate an immediate scoped region/handle containing stable identity and output-stream access, separately from eventual renderable content. Parent composition carries the handle without waiting for its first content item. The HTML renderer can emit a hole for a known region at deadline and route later output to it. Placeholder/patch operations belong to the HTML renderer/boundary policy, not necessarily HTML-specific methods on renderer-neutral component content. An alternative is that the caller allocates/registers the slot before scheduling the component; either implementation establishes identity before payload readiness. A first stream emission that itself waits on dependencies does not solve the issue.

Fallback content must likewise be available without requiring the blocked component result: use a boundary-provided fallback or generic empty slot until ready. A component-specific async fallback would be another pending computation. Construction must return/register the handle synchronously even if its content-producing routine suspends; exact eager-start lowering and reentrancy remain to specify. Do not equate handle availability with knowledge of all descendants—unknown dynamic structure still has genuine dependencies. This adjusts “returns a bare stream” to “returns an immediate composition handle exposing a live stream,” while preserving eager component work and recursive stream consumption.

**Component contract agreed, December 7:** invocation immediately establishes/returns a renderer-neutral scoped region with stable identity and a live output stream; starts eligible component work eagerly; and exposes the region in parent composition before content is ready. The renderer can emit a slot/fallback under the shared wait deadline, then route later content to the region. Placeholder/patch formatting is a renderer responsibility. Actual allocation location, concrete types/ABI, stream append/replacement protocol, activation/capacity mechanics and lifetime finalization remain implementation/design details. This supersedes the earlier bare-stream result sketch and proposal-only status for the region envelope; no implementation is claimed.

Static-output implication: ready static structure should be immediately available for serialization without waiting for unrelated async descendants or whole-component completion. Compile/coalesce static runs and drain available output directly where possible; no microtask, heap node or network write per static tag is required. Preserve valid ordered HTML structure: a pending child at the serialization frontier follows the shared wait/placeholder policy before later siblings are emitted into the shell. Async descendants that determine the parent structure still impose real dependencies. Transport buffering, flush policy and downstream backpressure govern when serialized bytes actually reach the client; “ready immediately” is not a guarantee of a network flush per emission. No streaming renderer implementation is claimed.

Implementation explanation proposed: caller-facing invocation returns the immediate Region handle exposing the readable output; internally construction allocates/registers scope plus producer/consumer state and starts generated component code with a writer/emitter capability. The producer writes ready typed output and child-region references, suspends/resumes on dependencies or capacity, and can continue after the handle has been returned. Allocation may instead be supplied by the caller as an optimization; that does not change the contract. Do not expose a globally shared append-only HTML buffer to independent children: give each region logically scoped output (physical storage may be shared) and let the renderer coordinate serialization/placement. Readable stream and emitter refer to one logical channel, not copied streams or a prefilled return collection. Producer state/captures live in owned continuation storage, not dangling constructor stack locals. Exact push/pull/queue implementation is open; emission respects bounded capacity. End of initial output, completion of server response and disposal of live reactive ownership are different lifecycle events and must not be conflated.

Toby suggests factoring repeated region creation/start/return into a shared function and wrapping the whole producer body in its invocation. Preferred example shape: `return region(parent, userId) { out, id => ... };`. The helper owns region registration and producer normal/error/cancellation completion; async lowering handles the specialized block and owned arguments. Initial output closes on normal body completion, not by repeated manual `finishInitial()` calls. Child/reactive scopes remain live as required. See the refactored [example](component-stream-example.md). Do not infer that upstream Goose permits escaping runtime block values: specialization and owned continuation storage remain required. This is an explanatory API candidate, not an implementation.
Toby connects this model to component children: independent children can make async progress concurrently, generate their own work/children, and progressively produce results. A useful architectural hypothesis is a common runtime foundation of scope-owned computations, dependencies/continuations and publication policies, with UI components and general processing pipelines as different consumers. This does not imply exposing GSX/component syntax for all backend jobs or one identical task/frame representation for every use case.

Sibling child computations need not await each other's completion. A parent should expose a child when its actual input dependencies permit; globally awaiting all parent async work before instantiating any child would introduce waterfalls. Dynamic child instances still require runtime ownership, identity, invalidation and cancellation; this is not a fully compile-time graph. A parent's rendering shell may publish while owned child computations remain pending, unlike a function's final completion/join contract.

Keep logical output position independent of readiness: later children may finish first but still target their own DOM/SSR slots. Page policies may reveal independently or together; no implicit append-in-completion-order rule. Server-to-client streaming needs explicit framing/placement and lifecycle coordination; concurrent computation alone does not provide the transport. Arbitrary shared mutations/effects and CPU multicore safety remain separate from async concurrent progress. These are design implications to investigate, not implemented capabilities or permission to replace Solid 2.0 boundary semantics.

Toby explicitly requests **configurable bounded waiting during ordered SSR traversal**: computations may finish out of order; if a component/boundary is not ready at its output position, the renderer may wait for a configured budget, then emit an identifiable slot/fallback and continue streaming subsequent page HTML. When ready, the component's HTML is delivered later as a framed patch for that slot. This is a publication/reveal budget, not a task cancellation deadline. Zero wait means immediate deferral; already-ready output can be emitted directly. Background computation/continuation ownership persists until completion, cancellation or scope teardown.

Keep ordered shell/slot emission distinct from later patch arrival order and browser placement. Use stable boundary identity plus generation validation for stale completions, explicit nested-boundary behavior and final pending/error/stream-close rules. Client handoff must not assume a raw copy of live server tasks/sockets. Still to decide: per-component versus explicit boundary configuration, when the wait clock begins (reaching the slot versus task/request start), hierarchical/global budgets to avoid cumulative per-slot delay, fallback content, resource caps/backpressure and what happens on disconnect or failure. This connects pipeline execution policy to renderer publication policy without requiring one identical scheduling algorithm. Queued under B020 with B005/B026 dependencies; no implementation started.

Latest question: a fresh maximum wait per component (especially repeated items of one type in a list) would accumulate and is undesirable. Proposed default, not yet accepted: one absolute initial-render deadline shared by a render scope, measured from a defined render-start point. At a pending slot the renderer can wait only until that deadline; once it expires, pending slots defer immediately while ready slots still emit directly. The budget bounds async waiting, not CPU time, transport flush latency or total response duration. Optional explicit reveal groups/list boundaries can share a deadline and publication policy; any local deadline should be capped by its ancestor/request deadline. No implicit grouping by component type and no renewed timeout per list item. Distinguish operational query/task deadlines (failure/cancellation) from render publication deadlines (fallback plus later patch). Clock origin, optional local caps, fairness and grouping syntax remain undecided.

**Decision accepted, December 7:** shared initial-render wait deadline is the current default direction. Boundaries control reveal behavior; queries/tasks retain separate operational deadlines. No fresh wait allowance per repeated component/list item. The preceding paragraph records the proposal that led to this acceptance; exact clock origin and boundary API remain open. Independent components should start eligible work early with substantial async fan-out, subject to bounded infrastructure capacity; readiness/publication does not impose an all-siblings execution barrier.

### Shared retrieval and cached rendered output

Toby requests configurable reuse at infrastructure and potentially language level: (1) reuse cached rendered component output for matching declared inputs/dependencies, including genuinely static no-input components, and stream that output; (2) let many reactive consumers depend on one shared retrieval from another system, reusing both in-flight work and completed values. This expands deferred B034 rather than authorizing cache implementation now.

Candidate semantic model: keyed shared async computations form shared data nodes; consumers can await/derive signals from the same node. Concurrent consumers join one pending retrieval, completed valid values are reused, and refresh/invalidation policy controls subsequent retrieval and coherent publication. Repeated declaration syntax could opt into reuse, but identifiers/parameters, scope and dependency identity need explicit rules. Request-scoped reuse is distinct from cross-request caching. Cache identity must include relevant ambient context (e.g. tenant/user/locale), declared dependencies and validity/version policy; no explicit props alone is not proof of static output. Do not automatically cache side-effectful operations.

Rendered-output caching and data caching remain separate layers. Output may need HTML plus associated state/binding metadata, with per-instance placement/identity, rather than blindly reusing markup with embedded IDs. Sharing an eventual immutable value does not automatically define stream fan-out: a single-consumer byte stream needs an explicit multicast/replay/buffering policy to feed multiple consumers. A consumer's disposal should not cancel a shared retrieval still needed by other consumers; cache work ownership and cancellation need specification. These details belong to future B034/B020 design, not a new cache subsystem in this prototype.

### Explicit typed ancestor/context requirements

Toby requires inherited component dependencies to be explicit in the component definition and statically checked. Conventional context/provider APIs are the reference terminology: descendants resolve a matching ancestor-provided value. Our language should reject composition where a required ancestor/provider is unavailable, rather than silently using ambient names, undefined/default values or runtime missing-provider errors. This is a language design direction for B011, not implemented syntax.

Explore a declared `requires catalog: CatalogScope`-style component contract, with a parent that explicitly provides that typed namespace/capability. A literal ancestor-component-type constraint is also an option if actual parent identity matters; do not silently replace the user's ancestor requirement with unrestricted structural injection. Required ancestor need not be the immediate DOM/component parent. Requirements must propagate through intermediate components, helpers, child slots, render callbacks and dynamic component types; each possible composition branch must satisfy them. A standalone reusable component may compile against its requirement contract; final composition must discharge it. Dynamic values/instances still use runtime storage even when availability is proven statically. Closest-provider/shadowing and exact-instance selection remain to specify.

These inherited dependencies count as real cache inputs alongside explicit props. Declaring their types/availability is necessary but not sufficient: keys/validity must account for relevant values or signal/data versions, transitive dependencies and children. Reading a nested signal must participate in invalidation, not just keying on the provider object's identity. Impure/untracked external dependencies remain a separate cacheability question. Cached markup/state still needs per-instance identity as above.

Toby suggests Go-style static structural satisfaction as a possible alternative to requiring a concrete ancestor type. Relevant analogy: Go interfaces are satisfied implicitly by matching method sets, not by matching struct fields. Proposed distinction: (1) a typed requirement states what operations/value shape a dependency must support; (2) an explicit provider key/role selects which dependency is intended. Structural compatibility alone should not choose an arbitrary ancestor with matching members. Candidate `requires pricing: MoneyFormatter` would bind an explicitly provided pricing role and check the supplied value against the contract. Distinct roles may have identical types, e.g. billing/shipping addresses. Concrete ancestor requirements remain an option when hierarchy identity itself matters. Structural versus nominal contracts, key identity (typed symbol versus textual name), nearest-provider shadowing and ambiguity handling remain unselected; do not infer adoption of a new general-purpose interface system.

Requested syntax detour: explore Goose's familiar word `from` for the inherited-input declaration itself, independently of nonlocal return semantics. Candidate `component Price(amount: Money) from (pricing: MoneyFormatter) { ... }` puts explicit props in the first parameter list and declared ancestor-provided bindings in a separate clause. This is new GSX syntax, not upstream Goose functionality or an accepted spelling. `from` would indicate the source of an input, not select a concrete component type by itself. Typed provider role identity, ancestor selection/shadowing and provider-side declaration syntax still need decisions. Compiler must discharge these requirements at composition, propagate contracts through children/helpers, and treat inherited tracked values as real cache dependencies. Another possible spelling puts `from` on individual parameters; no choice yet. Topic 6 is parked while this user-requested detour is discussed.

**Syntax decision accepted, December 7:** use a separate `from (...)` clause for declared inherited component inputs, e.g. `component Price(amount: Money) from (pricing: MoneyFormatter) { ... }`. This supersedes the proposal-only status in the preceding paragraph and the earlier `requires` sketches. Normal parameters remain explicit props; `from` bindings are typed requirements supplied by enclosing providers and checked at composition. Missing required providers are compile errors. Exact provider identity/selection, structural versus nominal matching, provider declarations and runtime storage remain open. This is the current design, subject to later revision, not implemented syntax. Return/error semantics remain separate; resume topic 6.

**Implementation status, January 1:** GSX implements `fn Child() from (locale: i64)`.
The nearest rendered ancestor with an ordinary prop named `locale` must
supply a value of the required type. An incompatible nearer provider is an
error. The default synchronous profile, job-free conditional views and
supported private async views perform this check. A requirement for a particular ancestor component identity
remains open. See the [current context reference](../reference/context.md).

Toby proposes interpreting chained maps as a known pipeline, e.g. `a.map(b).map(c)`, allowing the compiler to generate a per-item work frame carrying progress through both stages rather than eagerly enqueueing a separate microtask for every stage of every input. This is a direction to explore, not accepted surface syntax or a claim that upstream collection maps have these semantics.

Candidate semantics: progressive maps compose a pipeline description; a consumer or explicit activation runs a bounded window of per-item frames. A frame retains item sequence number, current stage, owned live state and pending-operation token. Execute runnable work until it yields/suspends or hits a fairness budget; on I/O completion resume the frame and invoke the next statically known stage directly where suitable. No promise/callback allocation per map edge is inherently required. Native/Wasm continuation state is compiler generated; async I/O still needs wakeup/completion dispatch. This is pipeline fusion, not necessarily CPU multicore execution.

Input-order publication uses sequence numbers plus bounded completed-result storage. Bound admitted-but-not-delivered work (or apply equivalent buffer/byte budgets) as well as active I/O to avoid unbounded accumulation behind a slow first item. Completion-order delivery can publish as soon as a frame finishes. Shared dependencies/branches and fan-out may later require richer frames/coordination; do not assume every graph reduces to a linear frame.

Semantic boundary: eager list `map(b).map(c)` ordinarily completes the first map before starting the second, while a progressive pipeline may run `c(a0)` before `b(a1)` finishes. Fusion must be part of the defined pipeline semantics or proved safe, not applied blindly to effectful eager list maps. Ordered final output does not imply ordered intermediate effects. Arbitrary stage repartitioning/parallelization is constrained by effects, stateful transforms, ownership and declared execution policies. Exact language-level map versus ordinary generic builder methods remains open; compiler-known stage functions alone do not require magical method names.

Compiler/runtime explanation: compile resumable frames/continuation states and dependency/scope metadata; runtime activates ready work and resumes it on I/O completion, preserving local sequencing. This resembles event-loop task scheduling conceptually, but native/Wasm work is not necessarily one JavaScript microtask per statement/function. Queueing, synchronous execution until suspension and scheduling granularity remain implementation choices. Ordering applies to delivered results; a side-effect-only group has no meaningful input-versus-completion result order unless it emits explicit completions/results. Concurrent external effects remain separately ordered.

Clarification proposed for the earlier examples: `mapConcurrent` would return a progressive `Stream<File>`-like value, not a `List<File>` or an implicit task for the entire list. A `collect` operation would be an ordinary generic library method/function consuming an async sequence and producing an eventual owned list. Exact `Stream<T>`, async iterator, task/effect representation and method-definition mechanics remain undecided; existing bounded scalar stream runtime is not this general implementation. Automatic async waiting must not imply automatic stream collection.

Still unspecified: cold/lazy versus hot/eager construction and ownership/single-consumer versus sharing. A coherent candidate is that pipeline construction describes work and consumption activates bounded execution; explicit spawned tasks could differ. Discuss this rather than assuming it follows from the earlier examples. For a concurrent loop, ordered delivery of produced values is distinct from ordering arbitrary body side effects. Sequential input-order side effects require an explicit publication/consumer stage or serialization; an order argument alone cannot promise this.

**Decision:** Pending.

## 3. Structured task ownership and cancellation

**Status:** Current ownership direction accepted. Explore component/request scopes, joins, supersession, disposal and intentional background work. Compare compiler-inferred ownership with explicit scope APIs. B003 is a runtime foundation, not complete static enforcement.

Starting proposal: owned child work may not silently outlive its scope. Normal function completion joins owned tasks (topic 1); component disposal/request teardown cancels now-unneeded owned work and prevents late publication. A component can publish a shell while its scope remains alive. Shared retrieval belongs to a shared owner rather than whichever consumer subscribed first; removing one consumer must not cancel work still needed by others. Intentional background work requires explicit transfer to a longer-lived owner, not an unowned fire-and-forget operation. Cancellation is a lifecycle request with defined cleanup, not a promise that an external side effect can be undone. These are proposals for topic 3, not fully accepted cancellation semantics.

**Decision accepted, December 7:** automatic ownership by the current scope, with explicit transfer to a longer-lived owner for intentional background work. Normal function completion joins children; scope teardown cancels exclusively owned unfinished work and prevents late publication. Stopping a pipeline stops admission and cancels unfinished owned work. Shared operations must retain ownership independent of any one consumer and are not cancelled merely because one consumer leaves. Rendering a placeholder is not scope teardown. Cancellation cannot guarantee rollback of external effects. Exact cancellation propagation, shared-owner lifetime, failure policy and transfer syntax remain to specify. This is a design decision, not newly implemented behavior.

## 4. Linear resources and typed workflows

**Status:** Selective exclusive ownership accepted; protocol details remain open. Compare selective resource/protocol checks with universal linear values. Explore response bodies, connections and transaction finalization, including sharing, moves and cleanup.

Starting recommendation: investigate selective protocol/ownership checking for exclusive resources, while keeping ordinary values and shared reactive signals convenient. Example: committing/rolling back consumes a transaction handle, and further use fails compilation; consuming a single-reader response body twice is rejected. Distinguish at-most-once use (affine ownership plus deterministic cleanup) from Par-style must-consume obligations (linear), and distinguish both from typestate/protocol transitions. A dropped transaction could automatically roll back rather than forcing an explicit call on every path, but that is a proposal. General borrow checking, resource declaration syntax and cleanup semantics are undecided. No adoption yet.

**Decision accepted, December 7:** adopt selective exclusive ownership/at-most-once consumption for resource handles, with scope-owned cleanup for abandoned resources, rather than requiring explicit consumption on every path. Ordinary values and shared signals do not become universally linear. Compiler checking should prevent reuse of a consumed exclusive handle, including aliases/transfers, rather than checking only variable names. Resource protocols, borrowing, cleanup failures/async cleanup and transaction rollback contracts still need specification. Queued as B050; no implementation begun by this discussion.

## 5. Deadlock and cycle prevention

**Status:** Practical cycle protection accepted; detailed algorithms remain open. Separate reactive dependency cycles, runtime wait cycles and resource deadlocks. Specify what can be prevented or diagnosed and what restrictions each guarantee needs. Protocol types alone do not prove global deadlock freedom.

Starting recommendation, not yet accepted: reject provable instantaneous dependency/wait cycles at compile time; detect cycles introduced through runtime-managed dependencies when practical; do not claim whole-program deadlock freedom. Delayed feedback through event/time boundaries is distinct from an unsatisfiable immediate dependency cycle. External DB locks and arbitrary foreign blocking operations remain outside a complete internal wait graph. Also consider bounded executor capacity deadlocks (parents retaining all slots while awaiting children needing those same slots); scheduling/admission rules must address these rather than relying on deadlines alone. Evaluate whether stronger restrictions are justified after concrete examples.

**Decision accepted, December 7:** reject provable dependency/wait cycles at compile time, diagnose cycles in runtime-managed dependencies where practical, and design bounded admission/scheduling to avoid capacity deadlocks. Do not claim universal deadlock freedom or require Par's complete structural restrictions. External locks/foreign operations retain their own errors, deadlines and cancellation. Preserve intentional delayed feedback as distinct from immediate dependency cycles. Specify precise cycle domains and supported guarantees during implementation; queued as B051, not implemented.

## 6. Typed errors and propagation

**Status:** Behavior accepted; syntax and concurrent failure details remain open. Compare explicit failure values, propagation and async boundaries; distinguish cancellation from failure and handle concurrent failures. Preserve intended Solid 2.0 UI semantics; connect to B005.

Starting proposal, not accepted: typed failures propagate through unresolved async dependencies without executing downstream functions with invalid inputs; allow explicit local recovery and UI error boundaries. Distinguish pending, cancellation, failure and valid empty data. Initial pipeline default could fail the result stream on an item failure and cancel remaining owned work, with explicit per-item outcome collection for partial success. This would be a higher-level policy distinct from B003's default join behavior (fail-fast without implicit sibling cancellation), not a claim that the runtime already implements that pipeline policy. Exact failure syntax, effect typing, concurrent error selection/aggregation, cleanup and shared-operation behavior remain open.

Toby asks whether Goose `return … from` is the right foundation. Verified in pinned reference §20/spec §7.9 and a compile/run: `fn parse(value: i64) -> i64 { if value < 0 { return 0, false from load; } return value; }` can exit `fn load() -> i64, bool`, printing `0 false` in the test. This is a statically checked nonlocal return to the innermost active target invocation, implemented by hidden return discriminants propagated through intervening calls. It returns values matching the target; it is not inherently a failure or cancellation primitive. The reference also documents the generic `exception::try`/`exception::throw` library built on it.

Relevant proposal: preserve Goose's typed nonlocal-exit vocabulary where appropriate rather than inventing unrelated exception syntax. Async lowering cannot merely unwind the original C stack after suspension: it must retain target-instance identity/lifetime in generated state and perform structured scope teardown/cleanup, rejecting new work and preventing late publication. An item failure, an explicit lexical return from a processing block, and exiting the enclosing whole operation remain distinct semantics. Reusable helpers should not be forced to name one particular caller; examine existing generic catch/throw idioms and ordinary typed results before selecting API. Concurrent failure arbitration/collection remains undecided. No async `return from` support is claimed by the synchronous test.

**Decision accepted, December 7:** typed operation failures propagate automatically through dependent async computations to a recovery boundary; downstream stages do not run on failed inputs. Permit explicit local recovery and explicit per-item outcome collection for partial success. Ordinary pipeline default stops on failure and requests cancellation of remaining exclusively owned work; shared work needed elsewhere is preserved. Cancellation remains distinct from failure. Reusable operations report failure without naming their caller; explicit nonlocal return retains its separate meaning. Goose's existing `return … from` and generic error-library mechanisms are implementation/API references, not a commitment to new syntax or a claim of async support today. Concurrent error selection/aggregation, cancellation settling/cleanup and static failure contracts still need specification. Queued as B052; no implementation started.

## 7. Termination and productive long-running work

**Status:** Recommendation accepted; universal termination/productivity proofs deferred. Examine terminating computations versus productive streams/servers, possible recursion checks, escape hatches and compatibility with Goose/foreign calls.

Starting recommendation, not accepted: defer Par-style universal termination/productivity proofs and keep general Goose computation available within upstream language constraints. Require bounded scheduling/queues, practical fairness and cancellation at defined suspension/checkpoints; optional diagnostics may catch provably non-progressing loops. Async I/O yields do not imply CPU loops or blocking foreign calls are preemptible. CPU-heavy/untrusted blocking work needs explicit execution policy/isolation or compiler instrumentation; deadlines alone cannot interrupt an event loop monopolized by synchronous code. Do not claim all bugs/loops can be detected or forcibly cancelled.

**Decision accepted, December 7:** defer Par-style termination/productivity proofs. Preserve ordinary Goose computation within upstream constraints; require practical scheduling fairness, bounded queues and cancellation at specified suspension/checkpoints. Consider optional diagnostics later, without promising universal loop detection or preemption. CPU-heavy synchronous work/foreign blocking needs a separate execution/isolation policy or compiler instrumentation; timer deadlines alone do not interrupt it. Track practical runtime work under B026; no new proof system is authorized.

## 8. Unified foundation versus selective adoption

**Status:** Selective adoption accepted. After the concrete topics, evaluate retaining task/signal/stream distinctions with shared scheduling versus a deeper channel/session foundation. Evaluate familiar authoring, LLM reliability, native/Wasm footprint and compiler complexity without assuming benefits.

Starting recommendation, not accepted: selectively adopt Par-inspired dependency-driven execution and ownership, building shared scheduling/continuation/scope/error/backpressure foundations, without turning all values into channels or adopting full session types/linear logic. Keep tasks (one eventual outcome), signals (current reactive value), streams (successive occurrences), and exclusive resource handles distinct. Components and processing pipelines compose these capabilities with different publication policies. Share implementation primitives where useful, not necessarily one universal node representation or scheduler for CPU execution and I/O. Continue to target Solid 2.0 behavior, Leptos Wasm guidance and Goose-native src/compiler/authoring. Validate with a small compiled async processing slice before any broad runtime rewrite. No implementation authorization implied by discussing the architecture.

**Decision accepted, December 7:** use shared execution/ownership primitives with distinct task, signal, stream and exclusive-resource concepts. Components and pipelines share foundations but retain distinct publication semantics. Do not adopt Par's universal channel foundation, full session types or linear logic. Preserve Goose-native src/compiler/authoring, Solid 2.0 behavior and Leptos Wasm guidance. Validate proposed lowering with a small compiled async pipeline before broad redesign; implementation still requires an actionable scope, not an automatic rewrite from this agreement.

Follow-up explanation: linear use means each owned protocol state must be consumed according to its type, not that a resource can have only one method call over its lifetime. A session type describes permitted ordered sends/receives/branches; each action advances to the next state, with the peer following the dual protocol. Session typing alone does not prove global deadlock freedom; Par adds structural communication constraints. Our selective exclusive-resource approach enforces at-most-once consumption plus cleanup, without universally requiring all values to carry these protocols. Relevant [Par duality documentation](https://par.run/book/processes/duality).

## References

- [Par introduction](https://par.run/book/): linear ownership, communication structure and totality.
- [Par overview](https://par.run/): automatic concurrency, progressive values and protocol examples.
- [Par repository](https://github.com/par-team/par-lang).
- [Concurrent downloader video](https://www.youtube.com/watch?v=tpICs7uG3n8).
- [Downloader source](https://gist.github.com/faiface/a6194bf3e7fc9539f11f1fe48d15076f).

Toby confirmed Par is the language remembered from the earlier Warp exploration. Historical research remains in responses.md; future ordinary discussion belongs here, not in that answer log.

December 12 topic 6 follow-up: parallel B052/B005 investigations are consolidated in [error-boundary-review.md](error-boundary-review.md). The existing accepted propagation/exclusive-cancellation decisions remain. Named typed fallback/reset, public error projection, failure arbitration and retry-local-state rules are current proposals, not new accepted features. No generic local catch across suspension is implemented.

## Current discussion: immediate slots versus initial render waiting

Toby asks why the renderer should wait at all instead of emitting available
HTML, placing a slot for pending component output and streaming that output later.
This is viable: a zero wait budget is supported by the explicit low-level region
renderer. General compiler-generated/native streaming integration is still B020.

Recommendation, not yet a newly accepted default: drain ready synchronous work,
emit ready structure, slot genuinely pending output immediately, then stream
later generation/owner-bound patches. A positive initial wait budget is optional
and shared across the initial render, never restarted per component/row. Keep
critical pre-header status/redirect checks and required head/no-JS content as
explicit requirements rather than a mandatory arbitrary delay for all regions.
Small waits may avoid fallback flashes and patch overhead for nearly-ready work.
Reveal visibility and operational I/O deadlines remain separate. Immediate
slotting does not forbid coalescing ready bytes or transport backpressure.

References checked: Solid2 streaming shell/Loading/Reveal description at
https://www.solidjs.com/blog/async-solid-one-graph-two-machines/ and Leptos SSR
modes at https://book.leptos.dev/ssr/23_ssr_modes.html. Leptos distinguishes
out-of-order patches requiring JS from explicit blocking critical content.
No runtime policy/default or broad streaming implementation is changed by this
discussion. Continue the active B202 viewer layout fix.

## Render-wait configuration hierarchy — current proposal

Toby requests a rational global default, application-wide configuration in the
agreed executable Goose configuration, and possible per-page/per-component
control. This records the request; exact policy/API and default value are not
yet approved or implemented. B020/B110 own the integration.

Recommendation: framework/application default -> page initial-render budget ->
optional boundary-local cap. Start with a provisional0ms default (immediate slots
after bounded ready work), with positive page waits explicitly configured until
measurements justify a different default. A page setting replaces the inherited
default and establishes one absolute deadline from initial-render start.
A local cap can shorten the containing page/ancestor deadline, never extend it
or start a fresh duration when traversal reaches that component. For example,
a40ms page budget and5ms boundary cap mean deadlines T0+40 and T0+5; reaching
the boundary at12ms leaves no local wait. Ready output still streams inline.

Attach local policy to the render boundary/use site rather than hardcoding it
in the reusable component definition. One component can have different latency
priorities in a hero versus a footer. Prefer global/page controls first and add
local authoring only for a concrete need; no new GSX spelling or wrapper selected.
Page budget is a ceiling, not a guaranteed delay or per-component allowance.
Keep query/operational deadlines, critical pre-header requirements and Reveal
visibility separate. Zero page budget permits no positive component wait; a
page needing a waiting boundary must choose an adequate page budget.

No settings code or native streaming behavior is changed by this discussion.
The ordinary-Goose shared configuration direction is accepted; these renderer
fields/precedence are proposals pending agreement.


December20 implementation direction for B050: the user selects typed adapter
resource contracts as the declaration boundary, preserving ordinary values and
shared signals. This does not relax the accepted alias/transfer consumption
checks or scope-owned cleanup. Compile-time misuse diagnostics and actual adapter
cleanup are required; runtime counters alone do not implement the decision.


## December31 — cached SSG shells and later component output

Toby asks how SSG/static cached files could participate in out-of-order HTTP
rendering. This is discussion of the next B034/B114/B020 scope, not approval to
implement a new partial-prerender mode during the active server-storage batch.

Proposed first slice: build immutable static shell HTML plus a symbolic slot/
resumption plan. At request time create fresh owners, identities/generations,
state and dynamic work; send the shell promptly and append validated slot HTML/
state patches as components complete. TCP/HTTP bytes remain ordered; component
completion/placement is out of order. A route with server-produced late output
still needs a native/edge handler even though its shell was built in advance.
Pure static hosting can only perform later work through separate client fetches.

Start with cached uncompressed shell chunks fed into one ordinary per-response
gzip/Brotli encoder. That reuses rendering but still performs compression on
requests. Prepared compressed fragments are a later independently qualified
framing/decoder step; complete cached page variants do not establish it. Do
not reuse live owners/tasks or another request's serialized state, suppress
required lifecycle work, change deployment routes to fully-static by accident,
or add a new authoring spelling before a concrete contract is agreed.

Current working implementation remains complete-page SSG/cache delivery plus
existing streaming/output ownership machinery; generated cached-shell planning
and request-local slot materialization are still pending.

### Artifact production and storage — proposal for review

Prefer a cached shell with request-local slots as the next mixed-page proof;
keep complete-page SSG for entirely static routes. Cache expensive, pure,
repeated component output when reuse justifies lookup/storage costs. This is a
priority recommendation, not measured evidence that shells always win.
Precompressed fragment stitching remains a separate codec/framing experiment.

Separate artifact production from delivery: build-published immutable artifacts
can live in the deployment's static directory/Cloudflare Static Assets, while
runtime-generated entries need a writable cache or object store. Both can use
the same versioned render-artifact contract. Prefer a route bundle lookup and a
bounded hot cache over remote reads for every small component. Gandr owns
eligibility, dependency/context keys, schema/deployment versions and privacy;
environment adapters own storage operations and expose consistency/lifetime
capabilities. Never cache live request owners, task authority or personalized
state under a public shared key. Storage eviction must permit safe recomputation;
stale serving requires an explicit freshness policy.

Cloudflare options: Static Assets binding for build-published files; optional R2
for persistent generated blobs; optional Cache API for data-center-local hot
entries. KV is eventually consistent (cross-location visibility can take 60s or
more), so it is not the default for immediate post-mutation freshness. R2 direct
reads are strongly consistent, but a public CDN cache can remain stale. Strong
consistency does not establish local residency or lower latency. Workers cannot
persist runtime-generated entries by rewriting deployed Static Assets.

The existing `extensions/adapters/cloudflare` provides request/stream hosting;
external storage bindings remain B027 work. Awesome Goose and Goose Index were
consulted; targeted discovery did not identify a ready KV/R2 render-cache adapter.
Extend the existing provider boundary if this proposal is accepted, rather than
putting provider imports in components. No KV/R2 integration or shell API is
authorized or implemented by this discussion.

References: [Static Assets binding](https://developers.cloudflare.com/workers/static-assets/binding/),
[KV consistency](https://developers.cloudflare.com/kv/concepts/how-kv-works/),
[R2 consistency](https://developers.cloudflare.com/r2/reference/consistency/),
[Cache API locality](https://developers.cloudflare.com/workers/runtime-apis/cache/).
