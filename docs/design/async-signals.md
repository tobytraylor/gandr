# Compiler-generated async signals: bounded component slice

December 9, 2026. [Signals.gsx](../../examples/async/Signals.gsx) is real compiler input, available with its executing preview at `/examples/async-signals`. The compiler, application state, async continuations and publication rules are Goose. JavaScript supplies DOM, HTTP, clock and cancellation capabilities.

```goose
fn App() {
    signal input = 17;
    signal pair = loadPair(input);
    signal extra = loadPair(input + 10);
    signal total = pair + extra;
    return <p>{total}</p>;
}
```

`loadPair` is an ordinary user-defined async function from [Parallel.gsx](../../examples/async/Parallel.gsx), compiled using the [scalar function machinery](async-compiler.md). Its two independent requests overlap; the two signals also start independently. Calls are recognized by declarations and types, not fetch-like names. The capability adapter is [ordinary Goose](../../examples/async/signal-capabilities.goose). Its provisional `extern async fn` declaration is not a general server-function/FFI API.

## Build and generated ownership

```sh
scripts/gsxc examples/async/Signals.gsx --async-view \
  --functions examples/async/Parallel.gsx \
  --support examples/async/signal-capabilities.goose \
  --namespace async_signal_model --out build/async_signals
python3 scripts/build-async-signals.py
npm test -- --async-signals-only
python3 scripts/check-async-sanitizers.py
```

The Goose emitter [async_view.goose](../../packages/compiler/async_view.goose) generates a state model, async-function module, owned page coordinator and Wasm client. Functions and GSX share the expression AST. This profile supports **multiple statically expanded component instances with child lifetimes and dependency-coherent update groups**, up to **four async signals total**, integer/boolean, bounded string and flat record state with the existing 63-field limit. `examples/async/StaticComponents.gsx` covers a parent-provided async child input and an independent static sibling. Defined async functions take a bounded signature-sized sequence of i64/bool/bounded-string arguments and return an eventual scalar, bounded string or flat record. Nonempty argument lists must contain a tracked dependency; dependencies from every argument participate in invalidation. A zero-argument initializer runs once per owner. Synchronous pure helpers use the function profile's restricted single-expression form.

Generated owners reuse canonical B003 scope-owned tasks, stores, outcomes and generation checks. A retiring function frame must drain cancellation commands before replacement. The December 11 static ownership slice assigns separate lifetimes and exclusive cancellation to each instance. Disjoint changes may publish independently; one shared-input change remains coherent. Renderer/test interop can retire a child without disrupting siblings; dynamic mounting, DOM removal and child output streams remain unimplemented. See [current ownership contract](independent-async-children.md). Allocation is deliberately bounded rather than a production sizing contract.

## Initial rendering and resumption

The native `/async-signals` HTTP adapter starts the generated owner and overlaps its work without blocking the reactor. It sends the **completed initial HTML and matching ready state image** after all required values resolve. There is no observable zero/default async value. This is completed-response SSR, not streaming SSR, a loading boundary or B054 output-handle lowering.

The browser validates and copies that completed image, restores an idle owner and runs initial print effects. It performs **no initial refetch or DOM rewrite**. This example's state is 80 bytes. Manifest format 5 identifies `async-view-v1`; schema identity includes component input, async functions and capability adapter, so changes reject older images. Validation checks the supported layout, readiness and scalar constraints; it is neither authentication nor proof that every derived value was recomputed correctly by an untrusted sender. Pending native requests, task pointers and continuation memory are not transferred.

## Refresh and visibility

A source write stages into an owned write queue. The browser microtask starts work for the latest queued inputs while retaining the entire previous coherent view. Ordinary reads continue to see committed values. Compound targets accumulate queued writes, including writes made while a refresh is pending. Source-only event `latest(...)` can preview queued input without publishing.

When every required async signal and downstream memo is ready, the owner publishes sources, results and memos together. DOM changes precede effects. An older completion cannot clear a newer unflushed write or publish over it. Supersession cancels exclusively owned old work, and generation checks reject late callbacks. Reverting to the published input abandons a held refresh without refetching. Cancellation commands are drained before a retired program's storage can be reused.

## Quiet refresh and retry

The first refresh slice follows Solid 2's `refresh(target)` direction. A GSX event can write `refresh(pair);` where `pair` is a statically known async signal. The request is fire-and-forget: it re-asks the target even when its inputs have not changed, keeps the last coherent page visible, and does not introduce a loading flag or a refetch tuple. A zero-argument async signal can therefore retry with the same input after failure. A refresh target is the only job restarted; unrelated completed results remain ready. If newer source writes are already queued, they are committed as the refresh input before the target starts.

The source-backed examples are [Refresh.gsx](../../examples/async/Refresh.gsx), [RefreshDependent.gsx](../../examples/async/RefreshDependent.gsx), and [RefreshFunctions.gsx](../../examples/async/RefreshFunctions.gsx). Their native/Wasm/host checks are built by `scripts/build-refresh-async.py` and `tests/refresh_async.mjs`; the helper also emits `build/public/refresh-async.wasm` for the site/server integration.

The refresh request is carried through a transient owner write mask. It is not part of the serialized state image or schema. In-flight target work and its transitive async dependents are cancelled through the normal generation-safe task scope; dependent jobs restart only after the refreshed target settles. Unrelated jobs remain in flight. Cancellation commands are drained before replacement. A stale completion, disposed owner, or superseded generation cannot publish. Invalid targets are rejected before any queued source write is flushed. The current slice does not return Solid's settled promise from `refresh`; imperative awaiting and richer refreshable-store targets remain future work.

The first policy is conservative: a changed source can restart unaffected in-flight work, and the original single-instance specialization waits for its declared async signals. Static multi-instance programs now separate disjoint publication groups. Dependencies are static masks; this is not general branch-sensitive tracking, partial boundary commits or a dynamic reactive graph. The function profile still supplies dependency waits and reachable branch/await barriers within each invocation.

Failure or deadline retains the previous completed frame. A new input can recover. There is no same-input retry API, local async catch, user-facing error boundary or loading fallback in this slice. Disposal cancels pending work and prevents later publication. The demo's status display is generic host diagnostics outside the held view, not a new resource authoring API.

The direction follows Solid 2's [async reactivity](https://docs.solidjs.com/concepts/async-reactivity/) and [Loading behavior](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/): eventual values participate in reactive computations and refreshes retain a coherent prior view. This limited implementation does not establish full Solid compatibility. The [migration guide](https://docs.solidjs.com/migration/from-solid-1/) was checked; no removed resource, transition or explicit dependency API was introduced.

## Cooperative continuations — December21 source

The source compiler now applies the accepted cooperative yielding policy to
matched async-view owners. Compiled `while` and long counted loops pause at the
work budget and resume on a later host turn. Actions and server/RPC profiles
remain gated. Synchronous Goose helpers and native calls are not preempted.

Each job claims its program-scope owner when its `CONTINUE` work is drained.
`continue_work` checks the active phase, exact owner, yielded state and drained
wake before resuming. A fixed `i64[JOBS]` snapshot lets `continue_pending` resume
all valid claims once without copying large programs or resuming replacement
jobs. The Program-level pause remains effective through ordinary service,
clock advancement and external completion; none can bypass the host wake.

The browser reuses the existing task bridge's scope-owned `setTimeout(0)` turns
and cancellation. Native adapters use one aggregate timer per frame with
monotonic negative tags (`-2`, `-3`, ...; `-1` remains the deadline tag). A stale
tag returns before clock advancement; a matching wake advances time before
resuming work. Timer/tag admission failure disposes and drains the owner, then
returns one503 response. This preserves held writes and current/published view
coherence; it does not add a second scheduler or transfer native continuations
to the browser.

`tests/while_view.py` exercises aggregate claims in both owner emitters, actual
Wasm, no-refetch resumption, coherent refresh and replacement/disposal before
CPU timers run. `tests/while_view_browser.mjs` verifies the real DOM flow in
Chromium and Firefox. `tests/while_view_http.py` runs the real libuv adapter with
two pending owners, an unrelated timer, coherent SSR and disconnect cleanup;
a test-only transport copy checks one aggregate timer and one503 on refused
admission. It is not a benchmark or universal fairness/deadlock proof. The
signal adapter has this real HTTP evidence; the remaining matched adapter
changes do not imply separate runtime qualification of every auth/database
host. Evidence is under `build/dec21-async-view-yield` and `build/while-view-http`.
Private SDK15 includes this compiler/owner protocol. Its installed async-view
aggregate-continuation probe passes native/Wasm execution outside the checkout;
the local website publishes the matching code-only source group.

## Explicit limits

- Async initializers must directly call a defined async function with a bounded signature-sized sequence of supported typed arguments. Fixed arguments are allowed. A zero-argument or constant-argument signal starts during initial owner service, waits for its owned work, publishes coherently and resumes from completed SSR without refetch. Its ready value survives unrelated source changes. Ordinary `flush()` with unchanged sources does not rerun it; explicit `refresh(target)` repeats the same input through the existing owned generation. String arguments are copied into the owned payload store before dispatch; the [async string argument example](../../examples/async_string_args/Component.gsx) uses this path. Wrap an external capability in an ordinary async function.
- Async calls in dynamic markup, dynamic/nested ownership, nested/collection payloads, rich parameters/errors and iterators are rejected in this profile. Statically expanded component functions may contain the bounded async signal form, with static child lifetimes and dependency-coherent update groups. Other existing profiles retain their separate contracts.
- Async-dependent `latest(...)` is supported in event expressions with current-ready values and a retained published fallback. Private static async owners additionally allow direct scalar previews in supported input value/checked and control disabled bindings, including readonly scalar prop forwarding. A separate equality-checked publisher updates only those controls; ordinary content/effects retain their coherent frame. Initial rendering still waits for a valid image, and unavailable values are never fabricated. Arbitrary rendered expressions/props, UI/keyed boundaries, refs, Children, server functions/actions, streaming, drafts and dynamic ownership remain excluded from this control-preview slice. `untrack` of async-dependent data remains unsupported. Owner-aware event `flush()` and trailing scopes can publish ready work while retaining pending data; they cannot synchronously force unavailable I/O to resolve. See [latest](../reference/latest.md) and [flush](../reference/flush.md).
- In the same private static shape, direct rendered `isPending(value)` inspects an unrevealed source update through a named scalar source/result/memo or readonly reactive prop. It has its own status publisher and does not release held content/effects. It uses conservative dependency masks; bare manual refresh does not itself mark pending. Initial SSR still waits for a complete image. Event/initializer queries, boundaries/dynamic ownership, `affects` and generic ready/error inspectors remain unsupported; see [pending status](../reference/latest.md#inspect-a-pending-replacement).
- `refresh(target)` accepts only a statically known async signal in the async-view profile. It is fire-and-forget and does not return a settled promise yet; refreshable stores, arbitrary accessors, and explicit `affects`/pending UI markers remain unimplemented.
- Effects retain their print-only contract. No cleanup/general effect calls, `Loading`, `Errored`, `Reveal`, shared retrieval/cache ownership, optimistic lanes or local typed recovery is supplied.
- The transport admits at most 32 operations per connection under the unchanged 8,192-operation global cap; excess work fails admission. The SSR adapter has 16 request slots and bounded I/O bookkeeping. Broader admission, transport, server functions, streaming SSR and dynamic output ownership remain separate release work.

## Evidence

[46 runtime, native/Wasm parity, resumption and Chromium/Firefox checks](../../results/async-signals-checks.json), [14 compiler acceptance/rejection and schema checks](../../results/async-signals-cli-checks.json), and [30 combined native async ASan/UBSan cases](../../results/async-compiler-sanitizer-checks.json) cover this slice. [SignalDependencies.gsx](../../examples/async/SignalDependencies.gsx) additionally exercises async work dependent on an intermediate memo and independent owner disposal. The [complete normal suite passed](../../results/async-signals-regression.json), covering existing scalar, keyed, task, output and website behavior after changes to the shared bridges; the final description updates also pass all 48 site checks. These results do not close the broader B002/B004/B005/B006/B007 items.

The deployed Wasm retains its 256-page (16 MiB) maximum. The standalone conformance executable needs a larger 1024-page maximum because its long test function creates several large returned owners and temporary frames; both native/Wasm assertion output and the deployed browser client are checked separately. This is a memory-layout limit to reduce as frame storage becomes more specialized, not evidence that arbitrary component counts fit the deployed budget.

## Owned record/string results, December 10

The same page owner now accepts bounded string and flat shared-record results, with typed field reads and stored owned string memos. Coherent held views and completed no-refetch resumption are preserved. The separate `/async-records` example transfers an 856-byte pointer-free state. Owner job arrays use the actual declared signal count, up to four; the four-job rich-result case is tested. Scalar arguments, static page composition and the existing unsupported ownership/boundary/streaming features remain explicit. [Value contract and tests](async-values.md).

## Same-input refresh and retry — December 11

The bounded async-view profile adds the event action `refresh(pair);`, where
`pair` is a statically resolved async signal. Ordinary synchronous signals and
unknown targets are rejected. [Actual component](../../examples/async/Refresh.gsx)
and [functions](../../examples/async/RefreshFunctions.gsx) are exercised by the
native/Wasm conformance and host checks; the explorer at `/examples/async-refresh`
also exercises the native HTTP adapter and real browsers.

Refresh intent stays in the transient write queue until the normal microtask
flush. It uses the latest queued source inputs, retains the published coherent
view, and can retry unchanged inputs or a zero-argument async computation after
failure. The compiler computes affected async/memo dependencies: retry cancels
and drains the target and its transitive dependent work before storage reuse,
rejects stale completions, and retains unrelated jobs/results. Disposal still
rejects late completion. Normal DOM-before-effects publication is preserved.
Refresh intent is not part of the serialized state image.

While a static owner is pending, source edits that advance its inputs use the
compiler’s dependency mask to restart affected jobs. Independent jobs retain
their tickets and ready candidate results. Publication still waits for one
complete frame. Returning a pending input to its published value uses the
existing snapshot restore path.

This is a fire-and-forget event action, not full Solid 2.0 refresh compatibility.
There is no returned settled promise, `await refresh(...)`, `affects(...)`,
Loading/Errored boundary or general dynamic child ownership in this slice.
The raw client export is an interop/test entry, rather than a second authoring
syntax. No resource/refetch tuple or manual loading-state model is introduced.

Run `npm test -- --refresh-only` for native/Wasm owner and client-host checks;
the regular site/explorer suite supplies Chromium/Firefox integration.
[Focused evidence](../../results/refresh-async-checks.json) remains separate
from broader framework compatibility and performance claims.

## Independent static child lifetimes — December 11

The [new ownership slice](independent-async-children.md) extends static composition
with per-instance lifetimes, scoped cancellation and coherent/disjoint publication.
The original completed-response SSR and no-refetch contract remain. Historical
results above describe their original page-wide implementation; focused current
evidence is separate. General dynamic output, UI boundaries and streaming remain
open.

## First Loading extension — December 11

The [Loading profile](loading-boundaries.md) now adds nonnested first-readiness
visibility and retained refresh over existing owned jobs. Static/conditional
profiles without Loading retain their formats 5/6. The new profile is format 7
and still serializes completed native SSR only. No legacy resource authoring
API was added. Broader nested readiness, Errored/Reveal and streaming remain.

## Selected async call branch — December 14

B184 additionally supports `signal result = useLeft ? loadLeft(left) : loadRight(right)`
for one static owner and one conditional async signal. Only the selected source
arguments trigger work; inactive changes preserve the pending job and join its
coherent publication. Branch changes retire old work and reject late results.
Selector and argument inputs are source signals/constants; general memo/async
inputs, UI boundaries, dynamic owners and implicit branch caching remain open.
[Contract and actual source](conditional-async.md).

## Fixed async signal arguments — December18

`signal settings = loadSettings(7, true)` uses the same one-shot readiness as a
zero-argument call. No dummy mutable source is required to start work. It stays
a read-only async derivation despite having no tracked argument dependencies;
unrelated source changes do not invalidate it. Explicit refresh remains available.

Actual source: [Component.gsx](../../examples/async_constants/Component.gsx),
[Functions.gsx](../../examples/async_constants/Functions.gsx) and capability adapter.
`python3 scripts/build-async-constants.py` executes four native/Wasm parity cases;
`node tests/async_constants_browser.mjs` adds four real Chromium/Firefox checks.
Evidence is under `build/async-constants`, not historical `results/`. The website
teaching preview serves a build-time completed native snapshot, then uses the
controlled backend for explicit client refresh. It is not per-request async SSR
or async argument suspension inside synchronous ordinary Goose functions.

## Typed keyboard events — December18

The existing onKeyDown/event.key ABI now works in static async-view components.
The compiler uses the profile's owned string type for key data, emits a single
component identity for text/input/key handlers sharing an element, and reuses
ordinary owner staging, async input dependencies and coherent publication. No
browser application state machine or new event ABI is introduced. Native typing
and browser defaults remain enabled. General event modifiers, key prevention,
keyed/collection controls and an IME authoring API remain outside this slice.

examples/async_keyboard has native/Wasm conformance and Chromium/Firefox proof.
tests/async_keyboard_controls.py additionally checks combined input/key identity
and retention of a pending input request across an unrelated key update. The
teaching preview uses a build-time native completed snapshot, not per-request
async SSR. Reuse the existing event/typed-text runtime; no additional dependency.
