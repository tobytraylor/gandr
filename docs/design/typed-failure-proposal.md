B124 now implements the [internal owned-failure foundation](failure-runtime.md).
B125 implements the bounded authoring/fallback/error-image slice; [current contract](errored-boundaries.md) records its limits.

This investigation is superseded on shared API decisions by the consolidated
[review proposal](error-boundary-review.md); use its current contract for implemented scope; broader choices below remain proposals.

# Typed async failures and `Errored` proposal

Status: design proposal for B052/B005. This document does not authorize runtime
or compiler implementation. It records a small first slice for review and keeps
failure handling separate from the existing task scheduler.

## Goals and boundaries

An async operation needs three distinguishable outcomes: success, failure, and
cancellation. Cancellation is lifecycle control; it is not an application error
and should not render an error fallback. A failure belongs to the operation's
owner and may be observed by several dependents. The first implementation should
reuse B003 `Outcome<T>` and `Error`, B004 continuation frames, and B123 nearest
`Loading` scopes. It should not add a resource/cache authoring API or a second
scheduler.

The Solid 2 migration guide treats `Loading` as first readiness and keeps pending
change indicators separate, while the `Errored` primitive provides a boundary for
failed owned work. Those are useful behavioral references, not a reason to copy
Solid's JavaScript runtime. See [Solid's Errored reference](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/),
[Solid's Loading reference](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/),
and the [Solid 2 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md).

Leptos' lifecycle discussion is a useful Wasm warning: signal identity and owner
lifetime are related but not the same as the component/decision tree. Gandr must
retain an owned error value across an async suspension and invalidate it on
disposal; it must never retain a temporary C-stack handler. See [Leptos signal
lifecycle](https://book.leptos.dev/appendix_life_cycle.html).

## Proposed value and ownership model

The existing B003 categories (application, transport, decoding, deadline,
cancellation, capacity, invalid identity, and disposal) are sufficient for the
first slice. The current B003 `q::Error` contains only `kind`, `code`, and an
originating token. Keep it that way; add a separate generated safe `FailureInfo`
at the server/UI boundary with public category/code and an optional bounded
server-selected message. Never expose a native exception, database message,
path, secret, or stack trace by default.

Each owned async field stores `Pending`, `Ready(value)`, or `Failed(error,
generation)`. A failure is associated with the generation that produced it.
Disposal marks the owner closed before host cancellation, so a late completion
cannot replace a newer error or value. A retry increments the generation,
clears the old failure only at the retry boundary, and starts fresh owned work.
During a refresh, retain last successful content while replacement is `PENDING`;
once replacement is `FAILED`, show the error fallback rather than stale success
content. First readiness has no successful view to retain. This follows the
[Solid Errored caveat](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/#caveats):
a propagated rejection replaces the subtree, and reset/retry keeps the error view
until the new attempt succeeds.

Shared work keeps its own owner and error outcome. A consumer may project a shared
failure into its boundary without cancelling other consumers. Exclusive work may
be cancelled when its owner is disposed or when an explicitly fail-fast group
requests it. The accepted Par pipeline policy cancels the exclusively owned
pending remainder inside the failing work scope; independent UI siblings outside
that boundary continue. B003's lower-level `cancel_remaining` option remains
explicit and is not silently changed. Cancellation must remain visible as cancellation in diagnostics,
never be converted into `Errored`.

## Failure propagation

For a dependent graph, a failed input prevents dependent work from starting. If a
dependent task is already running, the owner records the first terminal failure
and drains/cancels its exclusive descendants. Independent siblings continue unless
the caller selected an explicit fail-fast group policy. A join retains every
terminal child outcome when using `ALL_SETTLED`; fail-fast chooses the first
failure observed by the owning event loop and retains child identity. Host
callback arrival cannot make independent network races deterministic across
hosts. For an identical event trace, stable field/node order can break a
simultaneous observation; do not claim reproducibility across different network
timings or adapters.

The view publication rule is atomic with ordinary signal publication: a boundary
may publish its fallback, ready content, or error content, but never a mixture of
old content and a new error. Hidden nested errors remain behind the nearest
unrevealed ancestor, just as hidden successful results do. Effects and event
bindings run only after the selected error view has been placed in the DOM.

## Authoring surface under consideration

The [consolidated proposal](error-boundary-review.md) recommends one named
fallback component form, `Errored fallback={Failure}`, with explicit
`FailureInfo` and `reset: fn()` inputs. These are new proposed compiler checks,
not supported async-view props today. Compose separate Loading and Errored
wrappers; do not merge them into another all-purpose boundary API.

Reset reuses the existing refresh machinery but has boundary scope, because the
failed content is hidden and cannot supply its own retry button. Do not add a
competing global `retry(signal)` API. Keep the fallback visible until recovery;
activation of a completed SSR error is not an implicit reset.

The existing Goose `exception::try<E>(body)` / trailing `catch` vocabulary may be
used by synchronous library code. It is not a new async UI mechanism and should
not be required around every signal. Async compiler lowering should represent
failure in the generated typed outcome/frame and provide a source-located
diagnostic when a failure is consumed without a boundary or explicit handling.

## SSR, resumption and security

Native SSR may render an error fallback only when the failure is complete and its
public projection is safe. The resumable image stores status, generation and the
sanitized error code, not a host exception or unrestricted text. Browser resumption
must not refetch a completed error merely to rediscover the same failure. Pending
native work remains outside the current resumable image contract and is not
silently serialized.

Server functions must classify errors at the server boundary. Public transport
responses carry a versioned safe category/code and optional bounded user-facing
message selected by the server; they do not serialize internal exception details.
Authentication, authorization and mutation policy remain separate concerns.

## First implementation slice

The smallest useful slice is a scalar async signal in one static component:

1. Reuse B003 `Error`, `Outcome<T>`, cancellation and generation checks.
2. Extend the B004 frame result to retain one sanitized failure alongside its
   existing scalar/string/flat-record result forms.
3. Add `Errored` around one child with a statically named typed fallback and a
   boundary-scoped reset callback. This extends the current bounded child
   restriction with a separately owned error view.
4. Make the first end-to-end gate a typed fallback with a boundary-scoped reset
   callback. Reuse `refresh` internals for the new generation, but expose no
   global `retry(signal)` API. Keep ready content while replacement is pending,
   then show the error fallback on failure.
5. Reject dynamic children, nested error boundaries, rich fallback expressions,
   external unresolved async props, error values crossing server/Wasm without a
   generated safe codec, and streaming/pending-work transfer in this slice.

### Concrete implementation seams

The generated async-view owner already has `status`, `error`, `failed`, and
`fail(...)` in `src/compiler/async_owners.goose`; its completion path calls
`fail` when a job returns a non-pending failure and retires the affected lane.
The scalar function profile has the corresponding `f::stop(...)` path in
`src/compiler/async.goose`; `src/runtime/tasks/async_frames.goose::stop` currently
ends the entire generated program, so local recovery requires per-frame failure
and handler routing rather than merely copying the owner error. The shared task
runtime in `src/runtime/tasks/async_tasks.goose` owns
`q::reject`, `finish`, `halt`, and cancellation-tree propagation. The first
implementation should extend those paths and their generated state/manifest,
not introduce another error store or worker queue.

`src/compiler/async_view.goose` currently clears `m.error` when beginning a
refresh. The proposed boundary state needs one distinction there: clear the
failure for the new pending generation, retain the last successful view while
pending, and switch the published boundary to its safe `FailureInfo` when
`fail(...)` settles that generation. `stop(...)` remains the scalar owner
failure path. Browser/native adapters continue returning `q::Error`; only the
boundary/server projection creates the safe public record.

Acceptance should cover native and Wasm parity, independent sibling progress,
first failure, failed refresh retaining content while pending and then showing
the error fallback, successful boundary reset, cancellation without an error
view, stale failure after disposal/remount, failure arbitration for an identical
event trace, sanitized server-function errors, and DOM-before-
effect ordering. Run focused compiler acceptance/rejection checks, native/Wasm
sanitizer cases, browser Chromium/Firefox publication checks, and source-backed
Learn/Reference/example checks. Do not run or publish the complete suite as proof
of this bounded slice.

## Decisions still needed

- Is `Errored` a sibling wrapper, a nested wrapper around `Loading`, or a combined
  boundary with two fallback properties? Choose one canonical spelling.
- A failed refresh retains content while pending, then shows the error fallback
  when it fails. Confirm this against the desired boundary UX.
- Should local retry preserve local component state? The proposal preserves owner
  state and generation-local values while replacing only the failed async result.
- Which error categories and codes are safe to expose from server functions?
- Should an unhandled async failure be a compiler diagnostic, a native request
  failure, or both depending on the route's rendering mode?

Until these are answered, B052/B005 remain design work. This proposal does not
claim `Errored`, typed async recovery, or failure-aware streaming is implemented.
