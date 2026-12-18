B124 now implements the [internal owned-failure foundation](failure-runtime.md).
The bounded authoring/fallback/error-image slice is implemented under B125; see [current contract](errored-boundaries.md). Broader proposals below remain design work.

# Typed failures and Errored: review proposal

Status: **original proposal, December 12, 2026**. This historical design is not a capability ledger; use the current contract for implemented scope.
This is the review entry point for the parallel
[typed-failure investigation](typed-failure-proposal.md) and
[Errored API investigation](errored-api-proposal.md).

## Recommended authoring shape

Use an ordinary named fallback component with explicit typed inputs. This
example informed the bounded implementation; use the actual source linked from the current contract:

```gsx
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <section role="alert">
            <p>{error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </section>
    );
}

fn WaitingReport(input: i64) {
    return (
        <Loading fallback={<p role="status">Loading report…</p>}>
            <Report input={input} />
        </Loading>
    );
}

fn View(input: i64) {
    return (
        <Errored fallback={Failure}>
            <WaitingReport input={input} />
        </Errored>
    );
}
```

The existing `Report` pattern still declares an async signal from an ordinary
async function. No resource tuple or author-written loading/error signals.
`fallback={Failure}` names a statically specialized component function; it
would not store an escaping Goose closure in Wasm memory. The compiler supplies
and checks the explicit `FailureInfo` and boundary-scoped `fn()` reset parameters.
There is no ambient error lookup or special `error.retry()` method. A value-only
static fallback is a possible second form for a distinct no-retry need, not a
prerequisite for an end-to-end implementation.

Current limitations matter: typed record fallback inputs, zero-argument callback
props in async-view, fallback mounting and reset capabilities need implementation.
Existing default-profile callbacks cover `fn(i64)`/`fn(bool)`, not this API.
The wrapper in this example keeps the existing one-component-child convention;
allowing builtin boundaries directly as children is a later normalization, not
another error-handling syntax.

## Behavior to implement

These recommended semantics follow the current [Solid 2 Errored reference](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/).
They are distinct from what today's Gandr diagnostic-only failure path does.

| Situation | Visible output and work |
| --- | --- |
| First request pending | Loading fallback; eligible sibling work starts eagerly. |
| First request succeeds | Normal content. |
| Initial request fails | Nearest applicable Errored fallback. Failed inputs never run downstream computations. |
| Ready content refreshes | Keep committed successful DOM while the replacement is pending. |
| Refresh fails | Replace the guarded subtree with the error fallback; do not silently retain success as though the refresh succeeded. |
| User selects reset | Keep the error fallback while retrying the failed sources and dependent closure. Success atomically restores coherent content; another failure updates the error fallback. |
| Relevant input changes while errored | Start a fresh attempt; remain in the error fallback until coherent recovery. |
| Fallback itself fails | Escalate to the enclosing Errored; never catch itself or retry in a loop. |
| Owner removed/cancelled | Dispose its work and fallback, reject stale events/results; do not turn lifecycle cancellation into an error view. |
| Completed error SSR activates | Retain the exact safe error fallback and start no requests until reset or a relevant input change. |

A reset replaces the **async attempt generation**, not necessarily the mounted
component's identity or its independent local signals. This is a recommendation
requiring review: preserve unaffected local state, explicitly retry failed
sources and their dependent closure, and avoid refetching unrelated successes.
Fallback controls have their own live generation. Once recovery/removal disposes
them, queued old reset events must fail their runtime generation check.

Nested readiness is not an error trap. An inner handled error must eventually
count as renderable error output so an enclosing Loading cannot wait forever
for a value that failed. Whether its range is currently materialized is separate:
hidden completion publishes no DOM/effects/events, and parent reveal emits the
current selected subtree once. Escalation to an outer boundary may replace an
otherwise pending ancestor. Test both wrapper orders; outer Loading alone does
not imply a retry spinner. Explicit pending/reset UX remains separate design.

Events and effect-apply failures need their own handling. An Errored boundary
must not promise to catch arbitrary asynchronous JS errors, traps, assertions,
or a C-stack exception after that stack has returned.

## Error data and ownership

Keep B003 `q::Error { kind, code, origin }` as internal task metadata. It already
exists. A proposed **FailureInfo** is a separate small, owned public projection:
public category/code plus bounded validated UTF-8 `message` (recommend a
256-byte first bound, subject to review). Private origin tokens, addresses,
SQL, paths and traces never become browser data automatically. Use one generic
safe projection for an unclassified failure; explicit application mappers may
select safe messages. Escaping HTML is still required for public text.

The first slice covers existing structured task failures; it is not arbitrary
user-defined `E`, typed `catch<E>` across suspension or complete B052 recovery.
Cancellation remains a separate outcome. Deadline failures may be presented;
normal disposal/supersession must not become user errors. Invalid host identities,
traps and broken invariants need a fail-closed diagnostic path rather than a
promise that every fatal condition can be recovered through the fallback.

First-observed failure latches the boundary attempt. Use stable node/field order
when several failures are observed in the same service turn. The same event
trace must replay consistently; different network completion orders may select
different failures. Reset clears the attempt, not an already-visible error before
a recovery is ready. Keep other outcomes for diagnostics where practical.

The accepted Par pipeline policy cancels unfinished **exclusive** work in a
failed work scope and stops downstream admission. Independent UI siblings outside
that scope continue; shared work needed elsewhere must survive. B003's raw join
default still fails fast without implicit sibling cancellation. The first UI
slice has no general shared-task cache and must not claim that cache is added.

## Concrete implementation gates

1. **Owned failure image and fallback lifetime.** Replace the current single
   diagnostic owner error with bounded nearest-error-scope state; record the
   attempt/fallback identity and safe projection. Extend rendering/visibility,
   validation and manifests using a new schema. A guarded failed field is not
   ordinary ready data. Keep separate outer/inner failure ownership and
   readiness/materialized ranges; no new scheduler.
2. **Useful retry UI.** Specialize the named fallback with the checked record
   and `fn()` capability; implement scoped reset through existing refresh,
   cancellation/draining and continuation machinery. Supply first failure,
   refresh failure, retry failure/success and input-change recovery in one real
   example. General escaping callbacks remain unsupported.
3. **Completed SSR errors.** Native rendering may finish with validated error
   output. Persist safe failure state in the **request state image**, not the
   build manifest. Restore without retrying. Keep pending I/O non-resumable.
   Add explicit safe RPC error codecs/versioning before claiming server-function
   failures have this behavior; retain generic host errors until then.
4. **Broader B052.** Add frame-local recovery, domain payloads and explicit
   per-item outcomes after their syntax/cleanup contracts are agreed. Current
   `async_frames::stop` terminates the entire Program; a local handler cannot
   just reuse that path and pretend the rest of the Program survives. Keep
   nested fallback escalation as a separately tested gate if the first profile
   admits only one error boundary.

Implementation seams: `src/compiler/lower.goose` (scope/prop checking),
`src/compiler/async_owners.goose` (`fail`, publication lanes and generation checks),
`src/compiler/loading_emit.goose` (visibility/range interactions),
`src/compiler/async_view.goose` (single-owner failure path),
`src/runtime/tasks/async_frames.goose` (`value`/`stop`),
`src/runtime/tasks/async_tasks.goose` (existing typed outcomes) and generated
native/server-function codecs. Ordinary Goose's optional exception library is
relevant to future local recovery; it is not a built-in exception mechanism and
is not an async implementation today. Leptos' [ownership discussion](https://book.leptos.dev/appendix_life_cycle.html)
informs retaining owned values rather than C-stack handlers; its Rust API is
not the authoring model.

Each gate needs source-backed examples plus focused compiler/native/Wasm and
Chromium/Firefox checks. Verify cancellation and stale failed/successful results,
DOM-before-effects, queued stale reset events, unaffected siblings, hidden nested
failure, safe text escaping and completed-error resumption without network calls.
Rejected/unsupported syntax should explain the supported scope. Full-suite and
benchmark runs are unnecessary for this design-only pickup.

## Decisions for review

1. Use `fallback={Failure}` with explicit `FailureInfo` and `reset: fn()` inputs?
2. Preserve local component state across reset while replacing async attempts?
3. Use a small public category/code and at most 256 UTF-8 bytes of safe message?
4. Treat an unhandled root failure as a sanitized HTTP error response before
   headers, and a terminal diagnostic/defined abort after response commitment?

Recommendation: keep Solid-compatible failed-refresh/error-retry behavior above,
start with the scoped named fallback and real retry button, and leave general
local `catch`/domain error syntax for the subsequent B052 gate. These are proposed
choices awaiting review, not new accepted language features.

References checked December 12: [Solid Errored](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/),
[Solid 2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md),
[Leptos error handling](https://book.leptos.dev/view/07_errors.html) and
[Leptos owner lifetime](https://book.leptos.dev/appendix_life_cycle.html).
