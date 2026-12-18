# Nested static Errored scopes — B145–B147

The actual source is [NestedErrored.gsx](../../examples/async/NestedErrored.gsx),
served at `/nested-errored` and `/examples/nested-errored`. Learn is
`/docs/concepts/nested-errored`; Reference is `/docs/reference/errored`.

## Ownership and invalidation

Up to eight static error scopes use the canonical B003 task package and existing
component lifetimes/publication lanes. An async signal routes projectable failure
to its nearest lexical Errored. Each scope owns its safe FailureInfo and fallback
generation; a sibling's failure and reset do not overwrite them. Cancellation and
disposal do not become displayed errors. Private diagnostics never become public
messages; internal failures/traps are not caught as recoverable domain errors.

Guarded fields aggregate descendants for subtree visibility/cancellation. Directly
owned fields remain separate for invalidation and restoration: changing a parent
input cannot clear a failed child with independent dependencies. Input changes
follow existing dependency impact. Explicit parent reset retries failed or
unfinished work throughout the guarded subtree and retains its fallback until
fresh data or a newly handled child failure permits recovery. An old retained
child fallback cannot discharge the new parent attempt.

Ancestor failure cancels exclusively owned subtree work and advances descendant
fallback generations. Hidden, stale, disposed and duplicate in-flight reset
capabilities reject. Local state remains retained; this is not a remount. Recovery
publishes required metadata atomically, including descendant epochs. The current
fallback contract stays pure intrinsic markup, safe member reads and reset-only
handlers. No new authoring syntax, escaping closures or second scheduler.

## Loading, Reveal and browser publication

Handled failure is output readiness only within its own subtree; it does not
make a failed result ready. Loading and Reveal retain their existing first-readiness
policies. Nested error ranges include ancestor error/Loading visibility. DOM
publication proceeds outer-to-inner and skips ranges already materialized by an
ancestor replacement. Hidden events/effects stay suppressed.

Restoring an error image creates fresh owners with no running requests. Only
nearest-owned async cells are marked failed; cancelled descendants are unfinished,
not fabricated failures. This distinction allows subsequent recovery to reach
successful owner status regardless of completion order.

## Image and bounds

Multi-boundary models use manifest16 / `async-view-errored-v2`, ownership10,
`nested-errored-v1` schema input and arrays sized to the actual boundary count.
The single-boundary layouts/profiles remain unchanged. Validation rejects unknown
masks, nonpositive generations, noncanonical inactive records, invalid/private
categories, negative codes, oversized/invalid UTF-8 text, nonzero text slack,
wrong schemas and missing required unhandled data. Only complete success/error
images resume; no sockets, tasks or pending frame state is serialized.

Existing bounds remain:63 fields/64 instances; four async signals without Reveal,
sixteen with Reveal; eight error scopes. The actual eight-error limit and all
three Reveal policies have generated native/Wasm and sanitizer probes. The
production client retains its existing256-page Wasm maximum; test probes use512.

## Limits and reference

Show/For on error pages, dynamic membership, arbitrary/failing/async fallback code,
fallback-thrown escalation, rich domain error propagation, event/effect exception
catching and streaming SSR remain open. The nested example uses local HTTP task
capabilities. Existing single-error server-function profiles are regression-tested;
combined multi-error RPC promotion is not claimed by this increment. B005/B052
remain partial, and this is not complete Solid2 conformance.

The [current Solid Errored reference](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/)
and [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md)
were checked December14. Retained retry, completed-error no-refetch and nearest
ownership inform this subset. Solid additionally permits failing fallback code;
Gandr currently rejects it rather than simulating escalation or catching traps.

## Focused checks

`npm test -- --nested-errors-only` builds the actual page and lifecycle/image,
Reveal-policy/eight-boundary and compiler probes. `node tests/nested_errors_browser.mjs`
checks native HTTP pages, DOM retention, generations, repeated reuse, real HTTP
recovery, source/preview, Learn/Reference and public capability publication in
Chromium/Firefox. The canonical profile requires five named checks and exact
source/artifact plans. Negative receipt checks reject missing/stale/failed proof.
Reports live in build/nested-errors and build/nested-error-variants; immutable
completion evidence is recorded in the batch checkpoint. Full suite, broad site
sweeps and benchmarks remain deferred.

Completion:51 main lifecycle/image checks and19 policy/limit cases pass in native
and executed Wasm with ASan/UBSan;16 main image and12 variant image/effect checks
pass. The actual source/example, native HTTP error recovery, docs/source provenance
and public feature/roadmap checks have20 Chromium/Firefox observations and a
current five-check canonical receipt. Broader hardening remains B150; no full
suite, broad sweep or performance run was performed.
