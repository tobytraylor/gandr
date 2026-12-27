# Par adoption and review ledger

Created December 7, 2026. This ledger preserves what we took from the Par discussion and what we left out, so experience can change those decisions. **All adoption is provisional. Deferred does not mean permanently rejected.** Review usefulness as well as correctness: a feature that works but complicates authoring without a measured benefit should be reconsidered.

Detailed rationale, accepted decisions and unresolved questions: [discussion record](par-design-discussion.md). Implementation tracking: [burndown](burndown.md). Solid 2.0 remains the behavior/API reference; Leptos informs Wasm engineering. Par is an additional architectural reference, not a replacement reference implementation.

## What “adopted” means here

The rows below describe selected design directions, **not completed implementation**. Existing foundations include the B003 typed task runtime, B048 bounded scalar streams and B049 scalar scheduling. They do not implement the general async language, compiled processing pipelines, generic chunk streams or streaming component renderer described here. Verify each capability against actual source/tests before claiming it works.

## Selected ideas to validate

| Idea | Current choice and limits | What should prove its value | Tracking |
| --- | --- | --- | --- |
| Dependency-driven async execution | Independent async `let` bindings may overlap; consumers wait for needed values. Signals add reactive invalidation. Explicit `await` sequences execution. Exact effect/control-flow rules remain open. | Real examples avoid waterfalls and manual joins without surprising side-effect order; compiler diagnostics remain understandable. | Topic 1; B004 |
| Progressive typed streams | Distinguish one eventual result, successive stream elements and a current reactive value. Explicit chunk versus stream signatures; producer/consumer syntax remains unsettled. | One-file download/transform/write remains incremental, bounded and understandable across arbitrary byte boundaries. | Topic 2; B047/B048 |
| Compiled per-item processing | Compile known stage functions/trailing blocks into resumable work, avoiding a global barrier between stages. Bounded admission with explicit input/completion delivery order; syntax is a candidate. | Multi-file pipelines overlap I/O, retain order when requested and avoid queue/frame/buffer growth proportional to the full input. Compare allocations and scheduling cost with a straightforward implementation. | Topic 2; B004/B026/B047 |
| Structured concurrency | Automatic scope ownership, normal completion joins, teardown cancellation and explicit transfer for longer-lived work. Shared retrieval is not owned by one arbitrary consumer. | Navigation, early exits, stream termination and errors leave no orphaned work or stale publication; ownership is easy to author. | Topic 3; B003/B007 |
| Selective exclusive resource ownership | At-most-once consumption plus scope cleanup; no universal must-consume rule. Alias/transfer, borrowing and async cleanup contracts still need definition. | Catch realistic response/transaction misuse at compile time without frequent ownership repair cycles or verbose boilerplate. | Topic 4; B050 |
| Practical cycle protection | Reject provable cycles; diagnose runtime-managed cycles where practical; avoid bounded-executor capacity deadlocks. No universal guarantee. | Useful diagnostics for actual cycles; nested task workloads progress under full capacity; intentional delayed feedback still works. | Topic 5; B051 |
| Typed failure propagation | Dependent stages skip failed inputs; explicit recovery and outcome collection. Pipeline default stops admission/cancels exclusively owned work. Exact syntax and concurrent error rules remain open. | Common code stays concise while partial success, cleanup, cancellation and shared-work failures remain predictable. | Topic 6; B052/B005 |
| Shared execution foundations | Share scheduling, continuations, scopes and selected coordination primitives across pipelines/components while preserving distinct semantics and representations where appropriate. | Reuse reduces implementation complexity and achieves native/Wasm parity without a universal engine that bloats modules or obscures behavior. | Topic 8; B004/B007/B020/B026 |

## Ideas not adopted, to reassess later

| Idea | Why left out for now | Evidence that should trigger reconsideration |
| --- | --- | --- |
| Universal linear values / mandatory consumption | Broader restrictions than our selected exclusive-resource model; uncertain authoring cost. | Repeated lifecycle bugs escape selective checks, or cleanup/ownership becomes harder to understand than a uniform obligation model. |
| General session types and dual protocols | Full protocol machinery is not yet justified by prototype requirements. Selective resource checks do not implement it. | Multi-step resource/stream/RPC protocols produce recurring invalid-state bugs or awkward hand-written state checks that a small typed protocol model could remove. |
| All values as channels / a universal process-calculus foundation | Retain task/signal/stream distinctions and avoid an unproven wholesale redesign. | Separate implementations repeatedly duplicate coordination or fail to compose; compare a concrete alternative on clarity, size, speed and compiler cost before changing foundations. |
| Par-strength global deadlock freedom | Would require stronger restrictions on communication/resource structure; current coverage is narrower. | Real managed deadlocks persist despite B051, or a restricted subsystem can gain a useful static guarantee without burdening ordinary code. |
| Termination/productivity proofs | Defer a major proof/checking system; use practical fairness and cancellation. | Runaway computations or nonproductive streams recur, or a limited opt-in checker solves a demonstrated problem with acceptable language restrictions. |

## Related choices that are ours, not claims of Par features

- Agreed component contract: invocation immediately establishes a renderer-neutral scoped region with stable identity and a live output stream, starting eligible work eagerly. Parent composition can reference pending child regions; the renderer can emit placeholders before content arrives and place later output correctly. This is design only; concrete types/ABI and stream update/lifetime protocols remain open. Reassess at the streaming-SSR checkpoint.
- Shared initial-render wait deadline, slot/fallback emission and later streamed patches; separate query deadlines and boundary reveal policies (B020/B005).
- Explicit inherited component inputs through `from (...)`, with compile-time provider availability; provider identity and structural matching remain open (B011).
- Shared retrieval and rendered-output caching (B034), still deferred. Their context keys, invalidation, sharing and replay contracts are not provided simply by adopting streams.
- Goose's trailing-block function arguments and `return … from` are Goose mechanisms. Reusing them across suspended computations requires new lowering and carefully specified semantics.
- The familiar processing syntax and ordered publication policy are our design choices; don't attribute them wholesale to Par or assume upstream Goose already implements them.

## Review checkpoints

1. **First compiled async pipeline:** compare dependency-driven source with explicit task code; check no unintended waterfalls, barriers, escaping captures or task-state explosion. Revisit syntax and fusion assumptions.
2. **Single-file then multi-file chunk processing:** test slow network/sink, arbitrary chunk boundaries, bounded memory, ordering, partial failures and cancellation. Revisit backpressure, ownership and whether protocol types would help.
3. **Dynamic components and streaming SSR:** test fan-out, shared retrieval, inherited dependencies, nested placeholders and navigation/disconnect. Revisit ownership/reveal separation and missing static contracts.
4. **Representative full-stack app and LLM-authoring evaluation:** compare source complexity, repair cycles, compile latency, native/Wasm bytes and runtime performance. Simplify adopted features that do not earn their cost; reconsider deferred mechanisms against observed problems.

At each checkpoint, record actual evidence, status (retain/revise/defer/remove/investigate), and rationale here. Review only the relevant questions; this ledger does not authorize implementing every deferred idea or blocking ordinary progress on a comprehensive study. When an accepted decision changes, preserve its history and update the current language contract/backlog.

## Review history

- December 7, 2026: initial ledger created at Toby's request after the eight-topic discussion. No new implementation or performance results claimed.
- December 7, 2026, first runtime evidence (B054): [81 region checks](../../results/regions-checks.json), including native/Wasm parity and real Chromium/Firefox HTTP/placement; [31 ASan/UBSan cases](../../results/regions-sanitizer-checks.json); full regression suite 464 checks. Retain scoped identities, independent producer scheduling and renderer/publication separation provisionally. Backpressure required more than an output queue cap: reserve parent/progress credit, bound producer admission and I/O separately, and limit deferred patch assembly. Two producers each emitted 2000 records with only two aggregate buffer slots. One I/O permit still completed a component with two independent inputs. Nested pending slots were placed inside late parent patches and filled later. These support the explicit-frame runtime model; compiled async authoring, automatic dependency analysis, static resource checks and native HTTP streaming remain unproven. No evidence yet requires full session/linear types or universal channel representation. Reassess those at the existing checkpoints rather than treating their omission as settled. The demo Wasm measures 144,276 bytes raw / 49,604 bytes gzip; this is a first implementation measurement, not an optimization result or full delivery-size comparison.

- December 8, 2026, additional lifecycle evidence (B010): [33 keyed checks](../../results/keyed-checks.json) and [seven native sanitizer cases](../../results/keyed-sanitizer-checks.json) validate retained per-item state, selective whole-record publication, source/child authority and generation-safe event rejection across removal/reinsertion. Retain the scope/identity distinction. This bounded synchronous slice is not the compiled async-pipeline or streaming-SSR checkpoint: it has no async row producers, scoped task cancellation or general cleanup. No new evidence justifies adopting deferred session/linear/channel machinery. Eight pre-specialized slots per list increase code size and reserve state; revisit frame/template sharing and admission when general dynamic ownership lands, without treating this as proof of tiny Wasm or fully generalized component lifetimes. [Implementation limits](keyed-rendering.md).

December 8, B062 client application checkpoint: the [GSX benchmark table](../../tests/fixtures/collections/table/App.gsx) now exercises reusable runtime row templates, bounded string values, queued draft updates and keyed identity at 10,000 rows. [Browser evidence](../../results/collections-checks.json) and [stored CPU runs](../../results/framework-benchmark/runs) are useful application-size/performance evidence, but this is client-only synchronous work. It does not validate Par-inspired async dependency scheduling, stream fusion, typed async recovery, shared retrieval or full-stack LLM authoring. Retain those questions for the existing checkpoints; no new adoption/rejection decision is made during the parked discussion. The measured application is about 103 KB raw / 31 KB gzip Wasm and initially slower than the same-machine vanilla reference. Profile template parsing, copies and scans before assuming language/runtime changes are needed; this evidence does not justify adding deferred linear/session/channel machinery.

December 9, first compiled async-function checkpoint (partial pipeline evidence): [B004](async-compiler.md) now lowers scalar functions to generated Goose continuations using canonical B003 tasks. [42 native/Wasm/HTTP checks](../../results/async-compiler-checks.json), [19 compiler CLI checks](../../results/async-compiler-cli-checks.json) and [16 ASan/UBSan cases](../../results/async-compiler-sanitizer-checks.json) validate independent/dependent execution, pure helpers, explicit await/branch reachability, unconsumed owned-work joins, out-of-order results, stale generations, root failure/cancellation/deadlines and bounded admission failure. Retain dependency-driven authoring and shared typed ownership: the source needs no graph IDs, per-edge callbacks or handwritten producer frames. Generated frames are reused without warmed Wasm memory growth in the tested sequence. Explicit field initialization avoids a pinned Wasm compiler's nested-default-construction diagnostic; native/Wasm output parity is verified rather than assumed.

This is initial scalar pipeline evidence, not per-item stream/map fusion or the async reactive-component/SSR checkpoint. Root-exclusive ownership is much narrower than general dynamic scopes/shared work. One-i64-argument/result and finite acyclic-call restrictions keep the first slice testable; assess whether richer types and compiler cost preserve the concise authoring benefit as it expands. The provisional external-capability form and ordinary Goose adapter still need general integration. No evidence here establishes full B004/B005/B007/B051/B052 completion, universal deadlock freedom, async recovery, termination proofs, tiny complete apps or production fairness. Continue to defer full session types/universal channels/linear logic and test them against concrete future problems rather than implement them now.

## Sources

- [Par introduction](https://par.run/book/).
- [Par overview](https://par.run/).
- [Par duality explanation](https://par.run/book/processes/duality).
- [Par repository](https://github.com/par-team/par-lang).


December 9, first async reactive-component checkpoint: [the bounded async signal bridge](async-signals.md) reuses generated scalar functions and B003 task ownership in one static root component. [46 runtime/parity/HTTP/browser checks](../../results/async-signals-checks.json), [14 compiler checks](../../results/async-signals-cli-checks.json) and the expanded [30 native sanitizer cases](../../results/async-compiler-sanitizer-checks.json) exercise independent signal fan-out, async dependencies through memos, whole-owner coherent publication, supersession, deadline/failure retention, cancellation draining, newer unflushed writes and independent native owners. Completed native SSR transfers an 80-byte validated image; browser activation neither refetches nor rewrites the DOM. Retain dependency-driven authoring and exclusive scope ownership: the source expresses signals and ordinary functions, without callback graphs or handwritten producer frames.

This is an early component checkpoint, not the streaming-SSR/representative-app milestone. The owner conservatively restarts work, uses static dependency masks and waits for all declared async signals. No dynamic child/output-stream lowering, Loading/Errored/Reveal, shared retrieval, richer values, local typed recovery or per-item stream/map fusion exists. A larger conformance executable required more activation arena space than the deployed client: keep memory limits measurable and reduce fixed frame/storage overhead as generality grows. No observation here warrants adding full linear/session types or a universal channel engine. Reconsider those deferred ideas against concrete exclusive-handle/protocol, stream and representative-app failures; preserve separate B005/B006/B007/B020/B050/B051/B052 work.

December 9, first typed server-function checkpoint: [B016](server-functions.md) extends the same owned function/async-signal machinery across a generated native/browser boundary. Native SSR invokes real bodies in process; Wasm uses generated scalar POST references. Current HTTP disconnects propagate browser abort/disposal to exclusively owned native backend work, with generation checks retaining publication safety. This is a concrete cross-process ownership experiment, not general distributed structured concurrency: cancellation is best-effort through the supported HTTP adapter, and no rollback, shared-operation lifetime, rich protocol/session types or driver preemption is established. Retain explicit server location and simple typed authoring; reassess deferred session/linear capabilities against real driver/stream/resource failures rather than expanding the language here.

December 9, multi-parameter checkpoint: the same generated frame model now owns up to four integer parameters across suspension. Native/Wasm conformance verifies independent argument expressions start before waiting and failed arguments cancel owned siblings; declared branch/await barriers remain. Generated RPC preserves argument positions, rejects wrong arity and signed overflow, and tracks dependencies from each signal argument. Keep this common machinery rather than introducing a second pipeline syntax. Rich payloads, stream iteration, sharing and dynamic scopes remain deferred to their existing milestones; multi-parameter support does not justify adding session types or claim general async graph completeness.

December 10, typed scalar checkpoint: boolean predicates now flow through the same owned async frames and generated native/browser boundary, with false as completed data and strict signature-based wire decoding. Internal deferred results cannot be resolved through externally supplied callback tokens. Retain the common task/continuation model; this type extension supplies no evidence for adding full session/linear types, generic channel syntax or shared-operation semantics. Rich payload/resource and stream milestones remain the relevant future review points.

## Owned typed results, December 10

The B009/B004/B016 extension keeps distinct task and signal publication semantics while adding program-owned rich payloads to existing continuation frames. A shared User record can cross native suspension, generated RPC and completed SSR/resumption without handwritten application frames. Tests exercise stale work, failure retention and bounded payload admission; this supports the adopted dependency/ownership direction. No channel/session-type foundation or universal linear value system is needed for this slice. Selective exclusive resources, general streams, dynamic output ownership and protocol checks remain deferred or unimplemented; bounded immutable result data does not decide their contracts. See [owned values](async-values.md).

December 10, zero-argument continuation checkpoint: defined helpers, async functions and typed server references now compose without dummy inputs. Native/Wasm fixtures exercise the same owned frame/codec paths, while a source-less async signal publishes through the existing owner and resumes without refetch. Retain the common continuation model; this removes an artificial authoring restriction without adding another pipeline syntax or graph API. It provides no new evidence for session types, universal channels, stream iteration or dynamic component ownership. [Extension contract](async-compiler.md#zero-argument-functions-december-10).

December 10, first external starter and callback checkpoint: a real external
project now compiles to a native SSR host and browser Wasm; Chromium/Firefox
verify resumption and retained DOM interaction. Static typed callbacks preserve
owner update authority and staged writes with native/Wasm parity. The browser-
persistent ToDo project remains a synchronous client collection example. Retain
explicit ownership and the existing reactive/task distinction. These examples
do not yet exercise shared retrieval, dynamic async component trees, streaming
SSR or general cancellation across navigation; they do not justify adopting full
linear/session types. The proposed issue-tracker application in
[application-state.md](application-state.md) is a future integration test, not a
completed representative full-stack/LLM-authoring milestone.

December 11 static-composition checkpoint: generated async functions now serve
several static component instances under one page owner. Native/Wasm checks
exercise dependency-driven child refresh, retained sibling values, failure
retention, cancellation and completed resumption. Retain the shared continuation
and coherent-publication machinery; this is not dynamic child ownership or
compiled progressive output. The handwritten B054 output runtime remains a
foundation for that separate milestone. No evidence here calls for full session
types, universal channels or termination proofs. B047 per-event delay also
preserves occurrence semantics separately from signal equality suppression.

## Independent static async child checkpoint — December 11

B007/B004 now separates static component lifetimes from dependency-coherent
publication. Disjoint updates can publish independently; a shared change stays
atomic. The actual GSX example needs no pipeline/owner keyword. Native/Wasm and
focused host tests cover sibling isolation, stale handles, cancellation draining,
failed-group recovery, newer writes and no-refetch reversion. Nested fixtures
check parent retirement, owned Unicode payloads and retired computation suppression.
This supports dependency-driven authoring and explicit lifetime management beneath
it. It does not establish shared-cache ownership, dynamic mount/output protocols,
streaming SSR or browser-wide cleanup. No current failure calls for full Par
session/linear types or a universal channel engine. Revisit those at the already
planned exclusive-resource, stream and real application milestones. Full-project
testing is deferred for review; see independent-async-children.md.

## Conditional child checkpoint — December 11

The first Show slice adds renewable component lifetimes and actual DOM removal
without a new scheduling or channel syntax. Inactive branches neither seed their
source state nor dispatch tasks. Remount uses fresh generations and owned values;
parent/child nesting and cancellation/draining reuse the B003/B007 foundations.
Native/Wasm/ASan/UBSan fixtures include pending mount cancellation, late results,
shared coherence, nonzero seeds, zero-field output and epoch exhaustion. Fourteen Chromium/Firefox
publication checks also pass. This supports selective lifetime
checking beneath ordinary GSX; no observed issue calls for full Par linear/session
types or universal channels. Shared-task consumers, output streams and actual
application/resource milestones remain the points for reassessing deferred ideas.

## First Loading review — December 11

First readiness now controls visibility over existing B003/B004 jobs rather
than introducing fetch/resource tuples. Twenty-three native/Wasm lifecycle
cases (including ASan/UBSan) and 18 Chromium/Firefox publication checks cover
eager overlap, independent siblings, retained coherent refresh, cancellation
and generation-safe remounts. Boundary reveal retains the original child owner.
The selective ownership/generation approach remains useful; these cases do not
justify adding universal channels or Par linear/session types. Nested readiness,
shared tasks, streaming/backpressure and representative applications remain
future review points. Pending native work still cannot be handed off by copying
an image; B020 remains separate. See loading-boundaries.md.

## Nested readiness review — December 11

B005/B123 now partitions first readiness by nearest boundary while starting
eligible inner work eagerly. Thirteen native/Wasm/sanitized cases and sixteen
Chromium/Firefox checks cover both completion orders, hidden inner settlement,
coherent retained refresh, cancellation and renewed generations. Logical
readiness is separate from materialized output ranges; parent reveal serializes
ready child content once. Selective ownership remains sufficient for this
bounded case. Universal channels and linear/session types remain deferred, to
revisit at shared-task, streaming/backpressure and application milestones.
Typed failure recovery/Errored remains the next boundary design discussion;
this does not implement streaming producers or native pending-work handoff.

## B052 owned-failure foundation — December 12

Canonical tasks and component generations now have passive per-job failure
records and scoped reset authority in both generated async-owner profiles.
61 native/Wasm/sanitized runtime cases and eleven generated-owner cases cover
safe projection, cancellation, stale identities, initial failure/recovery,
queued-input invalidation and lifecycle reuse. A clock-before-resumption case
prevents starting work before the lifetime exists. This supports selective owned
state; it does not justify universal channels or session types. The module does
not decide shared/pipeline cancellation policy, implement local catch/domain
payloads or finish Errored. Reassess those at the boundary-rendering and
frame-local recovery gates. See failure-runtime.md.

## B005 boundary-rendering checkpoint — December 12

The bounded Errored implementation connects owned failures to typed fallback
rendering and fresh retry frames. Generated native/Wasm tests exercise first
failure, failed retries, safe completed-error resumption, local state retention,
deadlines and unrelated sibling progress. It supports the selected structured
concurrency direction: cancel only exclusively owned guarded work and reject old
results/reset authority. No universal linear/session type system was needed for
this slice. Shared tasks, domain/local recovery, nested fallback escalation and
streaming errors remain untested design gates; revisit deferred ownership ideas
when those introduce actual ambiguity. See [current contract](errored-boundaries.md).

## B005 Reveal publication checkpoint — December 12

B126 separates visible order from eager execution over existing owned tasks.
Native/Wasm/sanitized cases show later ready data can wait without stalling its
work, while unrelated owners continue. Browser checks verify controlled response
orders, retained refresh, scoped remounts and DOM-before-effects. Together only
waits for direct slots' first content; nested Loading can remain pending. Static
membership/flags and existing generations were sufficient here: no second task
queue, graph language or session-type system was needed. This supports the
selected dependency/ownership direction, not general streaming/pipeline claims.
Reconsider deferred group/ownership ideas when nested Reveal, shared work or
error composition introduces a demonstrated gap. See reveal-boundaries.md.

## B005 nested Reveal checkpoint — December 13

B128 uses a compiler-known group tree to compose readiness and publication over
existing owned tasks. Outer permission and inner local order stay distinct from
execution. Minimal readiness and full composite completion require different
queries but no second runtime graph or channel system in this static slice.
Dynamic membership, shared work and error composition remain the next evidence
gates before reconsidering deferred Par ownership/session ideas.


## B129–B132 boundary composition review — December 13

The same eager owned tasks now serve direct built-in nesting and a single
Errored scope composed with Loading/Reveal. No new task graph, queue or
resource API was needed. A handled failure is output readiness, not a fabricated
successful data value; unguarded work and visibility-gated reset still apply.
Focused native/Wasm/sanitizer cases exercise each policy and either error-slot
position, mixed guarded/unguarded readiness and whole-group failure/retry.
Browser checks exercise real resumption and retained retry ranges. This supports
the adopted separation of execution, readiness and delivery. General nested
errors, streaming transport, shared task/cache ownership and representative
application evidence remain open; no deferred linear/session-type system is
adopted by this increment.


## Full-stack boundary sample review — December 13

The same eager owned task model now spans native in-process server functions,
generated browser RPC and a standalone dashboard. Boundary readiness/order and
safe failure/retry need no separate frontend resource graph. HTTP cancellation
is checked after actual native work begins; this supports structured lifetime
ownership across the transport. The sample remains deterministic and bounded,
so it supplies no database/cache ownership, streaming transport or general
session-type evidence. Revisit those deferred ideas at their actual milestones;
this increment does not adopt a new linear/session-type system.

## Editable full-stack lookup — December 13

Owned text arguments now cross native suspension and generated browser RPC.
Superseded query lifetimes cancel without giving old replies authority over the
current signal. The existing frame/task ownership model remains sufficient;
no new source/sink syntax, session types or separate request graph was needed.
Ready-view retention and independent sibling execution remain distinct from
transport arrival. The dashboard still supplies no shared cache, streaming body,
database transaction or general concurrent stream evidence. Reconsider the
previously deferred ideas at those milestones, rather than treating this bounded
lookup as proof that all ownership cases are solved.

## Nested failure scopes — December14

Nearest error handling and independently retained sibling failures still fit the
same owned task model. Direct field ownership must be distinguished from guarded
subtree visibility/cancellation: clearing a parent dependency must not restart
an independent failed child. Completed error images retain safe values and epochs,
not running tasks; restoration distinguishes cancelled descendants from failures.
Native/Wasm/sanitizer and browser cases exercise these distinctions. No additional
pipeline syntax, general linear/session types or separate scheduler was needed.
Pure fallbacks cannot fail in this slice; reconsider escalation and richer typed
local recovery when actual failing fallback/domain operations are admitted.
Shared caching and streaming transport remain future review milestones.

## Explicit backend-write milestone: B157–B159

The action prototype reuses canonical owned tasks and generated continuation
frames for an explicitly invoked write. Reactive reads remain dependency-driven;
write dispatch is event-owned, never speculatively triggered by graph traversal,
SSR or resumption. Staged confirmed results and fresh scope identities provide
publication/lifetime discipline without introducing a general linear/session-type
surface. Native and executed-Wasm probes cover repeated writes and failure
retention; the real HTTP/browser path checks pending controls and no implicit
invocation. The static profile and process-memory backend remain limited.

No evidence here settles transaction rollback, database connection typestate,
shared-task cancellation or universal channel/session semantics. Revisit the
selective exclusive-resource ideas when B025 introduces actual database results,
connections and transactions. Deferred ideas remain open, not rejected.


## Native SQLite and trusted request contexts — B175/B177

The first real SQLite worker slice reuses canonical owned tasks, bounded admission
and copied result values. A single connection is serialized, while owner-side
service publishes worker completions. Actual cancellation, repeated use and
close/reopen probes exercise lifetime boundaries. Cancellation removes delivery
authority; a write already executing can still commit. This supports keeping
cancellation distinct from rollback instead of promising stronger semantics.

Request identity likewise stays with each generated program during suspension:
two generated requests finish in reverse order without exchanging contexts.
Neither slice required new pipeline syntax or a general linear/session-type
surface. The explicit one-database ownership restriction is a current runtime
contract, not compiler-proven exclusive ownership. Reconsider connection typestate
and selective exclusive-resource checking with transactions/pooling or concurrent
application usage. Shared-task caching and actual streaming transports remain
open review milestones; these proofs do not settle them.


B178 extends the request-local proof to generated SSR owners and shared/server
async-read wrappers. Two owners resolve in reverse order without exchanging
identity, while browser refresh creates a new server-owned context instead of
serializing the old native handle. Existing scoped continuations and admission
hooks suffice for this bounded model; no new linear/session syntax is justified.
Shared caches, transactions, streaming transport and production host contexts
remain the milestones for reassessing deferred ideas.

## December 14: shared-loop SQLite and conditional async signal proofs

B180–B182 provide concrete evidence for the adopted ownership boundary: a native
worker can complete later while the reactor alone owns scheduling/publication.
A typed result is copied before native storage is released; cancellation revokes
delivery authority while work storage drains. This does not imply database rollback
or justify linear/session types. The public memory-only example remains bounded.

B184 applies demand-selected dependencies to a source-driven ternary async signal.
Native and executed Wasm proofs start only the chosen call, retain the active job
across inactive edits, cancel on branch change and reject a late result even when
the host ignores abort. This uses compiler-known branch templates and ordinary
runtime task ownership; no generic graph interpreter or new authoring keyword was
needed. One static owner/signal is the first scope; general graphs and boundary
composition remain pending. Implicit branch caches, shared task reuse, unrestricted
stream pipelines and linear/session typing remain deferred rather than adopted.
Broader hardening is recorded under B150; this review does not authorize it.

## Required children-slot composition proof

B199 gives the selected attachment/ownership direction a small language proof:
one typed Children parameter is consumed once, with compiler diagnostics for
dropped/duplicate placements. It is selective composition checking, not a new
universal linear type system. Forwarding preserves caller bindings while the
receiving output hierarchy owns the child lifetimes. Executed native/Wasm
fixtures dispatch six eligible requests before any completion, publish wrapped
siblings independently and revoke descendant task/event authority on wrapper
disposal without stopping an outside sibling.

Existing generated owners and the canonical task package suffice; the slot
handles themselves are compiler-only. This supports retaining the concise
composition contract without adopting channels/session types. First-class
dynamic Children, renderer-neutral progressive output and streaming SSR remain
separate milestones for reassessing the deferred ideas. No broader redesign
or deferred-feature implementation is authorized by this review.


### December15 automatic-let implementation review

B215 supplies concrete evidence for the accepted dependency-driven let direction:
a pure calculation of the first result no longer delays an independent second
request. Native and browser-Wasm fixture traces agree before rendering is called.
The compiler checks readiness of both operands of non-short-circuit expressions;
actual dependencies, if selection and explicit await still control reachability.
This reduces explicit Promise.all-style coordination without adding a second
authoring syntax. It does not introduce Par's linear/session types, universal
speculation, automatic CPU parallelism or a general stream pipeline compiler.
Those deferred ideas remain subject to representative-app evidence. The new
slot/patch website animation is a teaching design illustration; it is not evidence
that compiler-generated streaming SSR has landed.


## December15 — first compiler-generated native output stream

B234/B235 now connect actual GSX producers to the existing typed component output runtime and bounded native incremental HTTP. The accepted distinction between starting eligible work and consuming output is observable: native shell bytes precede completions, independent values patch their own slots, and concurrent requests retain separate task/output identities. B003 retains task ownership; there is no second scheduler or singleton page owner. Output drain/backpressure and disconnect cancellation cross the real transport.

Initial producers may read readiness-checked construction fields; only the final coherent completed state activates the page Wasm. Native tasks/sockets are never copied into the browser. This validates a bounded part of Par-inspired dependency-driven execution, typed output and scoped cancellation. It does not validate general stream pipelines, linear/session types or dynamic async component graphs. The small static profile still rejects streaming Loading/Errored/Reveal, keyed ownership and rich displayed values. Reconsider the deferred ideas after those integrations or a representative application reveals a concrete need; this evidence does not authorize adopting them wholesale. Solid2 can also start work eagerly, so no unique-concurrency or measured latency claim follows from these checks.


## December15 — nested lifetimes and streaming boundaries

B237 retains one shared task implementation while emitting conservatively sized fixed frame layouts. The repeated-helper proof demonstrates why storage counts must follow concurrent call sites rather than distinct function names. Saved continuations are owned data; they do not retain an executing thread stack. This strengthens the existing continuation direction without a new allocator or universal channel representation.

B238 extends selected conditional lifetimes through nested unkeyed boolean branches. Inactive ancestors suppress starts, remounting creates fresh generations, and stale completion/event authority stays revoked. Browser verification exposed an important output distinction: inserting an ancestor already inserts its rendered descendants, so child publication must skip redundant placement in that pass. This is still reserved static storage, not unrestricted dynamic owner allocation or linear/session types.

B239 connects existing typed output to Loading fallback ranges and direct Reveal content ordering. Eager task starts remain independent of renderer visibility. A group's first output readiness differs from producer EOF; waiting for full queued output before consumption can prevent bounded producers from progressing. The implemented readiness gate, one shared initial deadline, retained anchors and generic fallback replacement have native/Wasm and real HTTP/browser evidence. Richer streams, nested streaming scopes, partial activation and production late-error recovery remain open.

These observations support the adopted dependency-driven execution and scoped output direction. They do not yet justify deferred universal channels, stronger linear/session typing or a broad Rx surface. Reassess those ideas at general dynamic streaming or representative-app milestones; this review does not authorize them.

## December21 — ordinary helpers across async suspension

The B004/B099 helper-import increment reuses the existing B003 task and owned
payload store. Foreign text/record values are copied before suspension; failed
conversion rolls back payload admission, and private server closures are kept
out of browser emission. Native/Wasm and actual async-view resume/refresh proofs
are in `build/dec20-async-imports/root-checks/report.json`. This supports the
existing owned-value direction without introducing a second scheduler, borrow
API or module syntax. Dynamic ownership, general borrowing, streaming handoff
and backpressure remain deferred to their existing contracts.

## December21 — cooperative async-view continuation owners

The bounded async-view extension reuses B003 work admission and the existing
browser/native timers. Claimed scope identities and fixed owner snapshots
separate a yielded program from its later wake; normal clock/completion service
cannot resume CPU work early. Native timer deduplication and iterative failure
cleanup keep the host bounded. Held publication remains distinct from task
progress, as shown by native/Wasm, actual Chromium/Firefox and real HTTP checks
under `build/dec21-async-view-yield`. This supports the accepted scoped,
cooperative execution direction without universal channels, a second scheduler
or arbitrary synchronous-call preemption. Actions/RPC continuations, general
dynamic ownership and universal deadlock/fairness proofs remain open.

## December23 — bounded child task ownership

The qualified B007 increment reuses the existing component lifetime
tree and one canonical B003 task scope. Child removal revokes the component
handle before cancelling its exclusive task references. Reclamation waits for
the canonical host queue to drain and for join pins to release; compatible
siblings and tasks outside the registry retain their own authority.

This applies the selected structured-ownership direction without another
scheduler or a universal channel representation. The
[internal contract](dynamic-child-tasks.md) keeps typed result storage owned by
its original store and does not claim arbitrary resource destruction. Native/Wasm
lifecycle, capacity, join pinning and warm-memory checks pass, alongside focused
native ASan/UBSan and exact-source publication. Generic
dynamic output, shared-consumer ownership, effect cleanup and GSX integration
remain deferred; this runtime seam does not settle their authoring APIs.

## December23 — queued action preparation

The bounded B014 application keeps its editable draft, pending proposal and
confirmed result separate while reusing the existing model queue and B003 task
identity. Admission rejects a busy event before any prefix writes; settlement
accepts only the current task token. The native proof executes the backend write
after its awaited gate, preserves newer queued edits, and rejects an obsolete
completion during retry. The generated Wasm client consumes the native codec's
result and suppresses late publication after disposal.

This reinforces the existing scoped-authority direction without a second
scheduler, revision counter or rollback runtime. Concurrent optimistic layers,
shared-read revalidation, backend transactions and general dynamic ownership
still need their own contracts. The focused native/Wasm evidence does not settle
those deferred designs or establish full Solid action compatibility.

## December23 — action and server continuation adapters

The B004 adapters reuse B003's existing `CONTINUE` work and scoped identities.
They add owner waiting checks and reactor timer bindings to the generated
action/RPC boundaries. Accepted I/O can settle while CPU frames remain paused;
only a matching drained continuation resumes them. Deadline, disconnect,
capacity, stale-wake and native-adapter cancellation routing checks pass in the
focused native/Wasm and ASan/UBSan probes. The generated action client consumes
an actual native-encoded result through a controlled fetch host.

This extends the shared execution foundation without a new scheduler or
authoring syntax. It does not establish fairness, general preemption, dynamic
output ownership or a universal pipeline engine. The scoped-authority and
bounded-work direction remains useful; the broader deferred designs remain
separate. Evidence is recorded in
`build/dec23-release/B004-adapter/qualification.json`.


## December24 — owner cancellation across real RPC transport

The bounded B002 callback-flush example now executes through generated native
SSR/RPC, the existing libuv transport and actual Chromium/Firefox clients. A
superseded or disposed browser owner aborts its RPC; the native owner drains
canonical cancellation and the held backend connection closes without a reply.
Ready local publications still update DOM before effects, while pending RPC
results retain a coherent view. Evidence: `tests/server_function_flush_http.py`
and `build/server-function-flush-http/qualification.json`.

This verifies the selected scoped-authority direction across a real loopback
transport without another scheduler. It does not establish production
deployment, dynamic ownership, universal channels or linear/session types;
the deferred designs retain their existing gates.


## December24 — bounded string effect publication

Private static async views now retain owned UTF-8 values through synchronous
helper application, with DOM publication before each apply and canonical
live-byte equality suppression. Native SSR remains effect-inert; actual Wasm
in Chromium/Firefox rejects corrupt owned images before effects and verifies
pending retention, retries, empty/bounded text and disposal. This reuses the
existing task owner and owned-text representation without channels, another
scheduler or an asynchronous cleanup policy. General lifetime composition and
dynamic owners retain their design gates. Evidence:
`build/dec24-three-hour/B008/qualification.json`.

## December24 — bounded mutable async updates

Integer `-=` lowering reuses the existing saved-frame cells and canonical B003
owner. Nested records still replace only the rebuilt copy-on-write root;
immutable boolean/text snapshots survive awaited replacements. Native/O2 Wasm
and ASan/UBSan checks cover scalar/record subtraction, cancellation, and separate
record-object/text-arena exhaustion without changing live prior payloads. This
adds no scheduler, escaping mutable reference, recovery handler or transfer API.
The existing scoped-authority and deferred broader-lifetime decisions stand.
Evidence: `tests/async_mutable_updates.py` and
`build/dec24-followup/B004-mutable-updates/`.


## December26 — reusable output authority for B002

Output handles now include a generation, and explicit detach/drain/reclaim
permits bounded slot reuse without reviving old output or I/O authority. The
renderer retains generation-qualified targets and reader pins until closure;
parents cannot reclaim unread or unreclaimed descendants. Native and executed
O2 Wasm conformance agree. This extends Gandr's existing scoped output runtime
rather than adopting another scheduler or memory arena. Runtime-sized keyed
membership and compiler-owned lifecycle remain the next integration boundary;
no dynamic GSX or streaming-SSR completion follows from this runtime change.
Evidence: `tests/output_lifetimes.py`.


December27 — compiled async keyed rows now reuse generation-owned task Programs
and the existing collection publisher. Each retained key keeps its pending work;
retirement cancels before storage reuse and late completions cannot reach a
replacement. The focused client O2/Chromium trace checks this boundary. No new
channel/scheduler library is adopted. Coherent refresh, streams and richer row
ownership remain deferred B002 work rather than inferred from this integration.
