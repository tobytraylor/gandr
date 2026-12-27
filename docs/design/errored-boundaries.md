# Errored boundaries: first compiler slice

B125 implements a bounded portion of B005/B052. Actual source is
[Errored.gsx](../../examples/async/Errored.gsx), shown unchanged at
`/examples/errored` and in Learn `/docs/concepts/errored`. Reference is
`/docs/reference/errored`. This is compiler-generated Goose, not a handwritten
application graph or a JavaScript state model.

## Authoring and behavior

`Errored fallback={Failure}` wraps one normal component (or Loading). The named
fallback takes a `FailureInfo` parameter followed by `reset: fn()`. Its body is
pure intrinsic markup with safe error-member expressions and reset-only click
handlers; no declarations, effects, components, head declarations or async work.
The first parameter may have another name. `FailureInfo` exposes `category`,
`code` and an owned UTF-8 message of at most 256 bytes. Default projections use
generic messages and code zero. Private task origins/codes are never copied into
this value. This slice does not add custom/domain failure declarations.

Independent guarded and sibling work starts eagerly. Loading handles first
readiness. Refresh retains the last coherent content; a projectable failure
selects the error fallback. Retry retains that fallback until recovery. A failed
retry advances the fallback generation, making old DOM reset authority stale.
A successful retry or relevant input change reveals coherent results while
retaining guarded local state and the independent sibling's DOM/lifetime.

Failure publication does not make failed values ready. Pending writes still
participate in the existing coherent-publication rules. Exclusively owned guarded
work is cancelled and drained; unrelated jobs continue even when their source
change shares a publication lane. Cancellation/disposal are not error displays.
Deadline failures are projectable; unsupported internal/fatal failures retain the
existing diagnostic failure path, rather than pretending to recover a Wasm trap.

Reset is accepted only for the visible failed generation and live owner. During
retry, after recovery, after disposal or following a newer generation it is
rejected. This is a special bounded compiler capability, not general escaping
zero-argument Goose closures. Content is retained as owner state while its DOM is
replaced; fallback itself has no owned effects or async lifetime in this slice.

## Completed SSR and Wasm resumption

Manifest format 9, profile `async-view-errored-v1`, ownership version 5 and schema
marker `errored-boundary-v1` distinguish the changed image. Other profiles keep
their formats. Model validation checks flags, positive generation, canonical safe
error/text fields, ready fields outside a failed subtree and Loading metadata.
Only complete success/error images resume. No task frame, pending request,
private task error, scope identity or reset closure crosses in the image.
Restoring an error starts no I/O; reset or changed inputs create fresh owned
frames. Native SSR waits for independently required sibling work before emitting
the completed image. It does not stream a pending shell.

The demo's **Fail panel** chooses a persistently failing negative input.
**Try again** retries the same input. **Restore input** repairs the source and
starts recovery. `/errored-boundaries/error` demonstrates completed initial-error
SSR using the same source/model and a native initialization event. Browser tests
control network outcomes to check successful retries separately from input repair.

## Current limits

One static Errored per page, at most four async signals, 63 fields and 64
instances. Show/For cannot share that page. Errored inside Loading, nested error
boundaries, fallback escalation, external async props, rich RPC error codecs,
server-function integration, event/effect exception catching, general local
catch/recovery and streaming SSR remain pending. Existing B003 and B124 ownership
machinery is reused. B005 and B052 stay partial.

The behavior follows [Solid 2's Errored guidance](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/)
and its [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md);
this is not full Solid compatibility.

## Focused verification

`npm test -- --errored-only` compiles the real example and runs generated-owner
native/Wasm lifecycle parity, ASan/UBSan, completed success/error/pending image
resumption checks and compiler guardrails. `node tests/errored_browser.mjs` checks
the real native page/explorer iframe and docs in Chromium/Firefox on reserved
port 5575. Reports live under `build/errored` during development; immutable review
evidence is archived separately at completion. Full-suite and broad-site sweeps
remain deferred until review.

A superseded failure that never published cannot renew the visible fallback
generation or replace retained healthy DOM. Invalidation restores committed error
metadata before starting replacement work; queued writes remain barriers to stale
error publication. The focused fixture includes this case.

Focused completion evidence: [immutable selected-source and test packet](../../results/batches/errored-20261213T032333Z/manifest.json). It records 33 native/Wasm lifecycle cases with ASan/UBSan, three image-resumption checks, 23 compiler checks and 24 Chromium/Firefox publication checks. Full suite was not run.

## B129–B132 composition extension

The restrictions above describe the original increment. Direct Loading/Loading,
Loading/Reveal, Loading/Errored and Errored/Reveal composition now follow
[the checked composition contract](boundary-composition.md). A handled error
counts as output only within its scope; unrelated data still gates readiness.
One Errored per page, static membership, completed-only SSR and existing bounds
remain. Nested errors, Show/For error pages, server-function errors and streaming
are still unsupported. Error composition uses format 13 / ownership 9.

## B145–B147 nested extension

The original one-boundary restrictions above are historical. The
[nested-error contract](nested-errored.md) adds up to eight static error scopes,
nearest failure routing, independent records/retries, ancestor visibility and
generation invalidation, and completed-state validation. Input invalidation
preserves independent child failures; explicit parent reset retries unfinished
or failed descendants. Pure fallback limits remain. Fallback-thrown escalation,
dynamic membership, rich errors and streaming stay open. Existing single-error
layouts and server-function profiles retain their contracts.


## Client-collection rows

The separate client-only async collection profile now supports one lexical
Errored per row, wrapping the component that declares its stable-key async
result. Its pure named FailureInfo/reset fallback uses the canonical safe
projection; siblings continue and retries retain the fallback with checked
row/attempt authority. The source and focused O2/Chromium trace are linked in
[async collection rows](async-collection-rows.md). This does not provide nested
dynamic error trees, escalation, native collection rendering or SSR/resumption.
The static-owner contracts above keep their existing image formats and limits.
