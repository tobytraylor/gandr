# Internal owned failure and retry state

B052's first bounded foundation is implemented in
`src/runtime/tasks/failure_scopes.goose`, with compiler hooks in
`src/compiler/failure_emit.goose`, `async_owners.goose` and `async_view.goose`.
It supplies internal state and lifecycle interop. It does **not** implement
`Errored` markup, fallback mounting, callback props, error DOM, completed-error
SSR/resumption, rich RPC errors or local `catch` across suspension. The
[Errored proposal](error-boundary-review.md) remains the next authoring discussion.

## Reused machinery

Canonical B003 tasks remain responsible for I/O, outcomes and cancellation.
`component_scopes` supplies component identity/generation. This passive record
owns no scheduler, queue, worker, callback or temporary C-stack handler.
Generated jobs embed one record each, rather than allocating one per HTML node.
Both existing async-owner compiler profiles use the same package; native and
Wasm never import copied task definitions.

Each record carries independent `state_id`, component handle, monotonic attempt,
phase, private `q::Error` and optional owned public `FailureInfo`. Phases are free,
pending, ready, failed, cancelled and closed. A successful committed SSR image
restores without starting a job; its failure record stays free until a new
attempt. Failure records/capabilities are ephemeral owner state, **not part of
that resumable image**.

## Failure and projection

A failure latches once for an attempt. A second observation cannot replace it.
Separate jobs keep separate records, including jobs in the same component;
this is not yet nearest-Errored aggregation or cross-job error arbitration.
A failed dependency still cannot produce a successful downstream value.
Current Program failure/owner publication/cancellation policy is preserved.
Normal cancellation and disposal are not application failures. Invalid internal
conditions have no public projection and close their failure record.

`q::Error` still contains only kind/code/origin. `FailureInfo` contains an
allowlisted category, nonnegative public code and fixed 256-byte UTF-8 message.
Its byte length and zeroed tail are validated on admission. Unknown/lifecycle
categories, invalid text, oversized lengths and malformed forged values reject.
`default_projection` uses generic category messages/code0, without private origin,
code or host diagnostic text. `safe(...)` explicitly opts into caller-selected
public text/code: it validates representation; it does not detect secrets or
sanitize SQL hidden inside arbitrary caller text. A server-side application
mapper must deliberately select safe content before any future wire exposure.
No RPC error codec is added in this slice.

The safe record copies text into owned inline storage. It survives a returned
stack/input buffer and remains available during a reset/restart. Successful
recovery or disposal clears its stored public bytes. Cancellation hides it;
an ordinary restart can retain the prior failure while a replacement is pending.
Ordinary HTML escaping remains the responsibility of a future renderer.

## Scoped reset and invalidation

`reset_cap` returns a `Reset` value bound to state identity, component identity,
component generation and attempt. `reset_with` consumes it by advancing the
attempt. The old cap then rejects, including while another retry is pending or
after recovery/disposal/remount. A cap for another job in the same component and
same epoch also rejects. Exhausted epochs cannot wrap or issue new reset rights.
The global identity allocator has the same exhaustion boundary as B003.

Generated native/Wasm owners expose internal `failure(owner, field)` snapshots
and `reset_failure(owner, field, cap)`. Reset drives existing refresh/continuation
machinery and may recover initial failure before a committed view exists. It
preserves unaffected local values and dependency-coherent publication. A failed
first-readiness Loading child can be retried through this lifecycle interop;
there is no authored fallback button yet.

Queued source edits publish before a reset. If those edits already invalidate
the failing attempt, the old cap rejects. Attempt authority changes at
invalidation, before cancellation commands finish draining, preventing duplicate
work during delayed frame reuse. Conditional removal closes records before
retiring their component handles. Remount creates a new state identity.
Unrelated component records and updates survive another job's failure.

A mutable live record belongs to its generated job. Do not duplicate and operate
on independent mutable copies as though they were independent owners: copied
state retains identity, just as copied B003 scopes do. Read-only snapshots and
owned public projections are supported; the canonical live record decides
whether a reset capability is still valid.

## Authoring, image and policy limits

`examples/async/FailureRecovery.goose` is a real code-only library demonstration
using manual B003 completions; its exact native stdout appears at
`/examples/failure-runtime`. It is not how a future Gandr app must author error
UI. Existing GSX Loading/refresh examples exercise compiler integration without
adopting unreviewed fallback syntax.

The compiler marks `ownedFailures:1` in async-view manifests and adds the
`owned-failure-state-v1` source schema marker. Existing model format numbers and
State layouts remain; new failure records are in Owner/Job, not native-to-Wasm
images. Native completed errors remain non-resumable; the native server still
requires a completed successful model image. Browser failure behavior remains
current diagnostic-only retained content, not the proposed Errored replacement.

B052 stays partial. The module does not create shared-task caching, decide the
future higher-level Par pipeline cancellation policy, handle arbitrary domain
payloads, unwind C stacks, or recover fatal Wasm traps. `async_frames::stop`
still stops a whole Program. Frame-local recovery and boundary rendering need
separate lowering and tests.

## Focused verification

Run `npm test -- --failures-only`. It exercises the canonical package with
61 native/Wasm runtime cases and ASan/UBSan, plus eleven generated-owner cases on
native/Wasm and under ASan/UBSan. These cover initial failure, held safe errors,
real reset/recovery, independent siblings, stale results, remount, queued-source
cap invalidation and single/multi-component profiles. LeakSanitizer is disabled;
no leak-free claim is made. Existing Loading and nested Loading focused suites
remain regression checks. Full suite and benchmarks remain deferred.

The browser clock regression now has a generated-owner case: advancing an
empty owner before resumption must issue no work until a component lifetime
exists. Required refresh/browser proofs exercise the actual client path.
