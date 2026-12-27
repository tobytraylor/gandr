# Loading boundaries

B005's first slice adds first-readiness visibility to existing B003/B004
component owners. It supplies no new fetch primitive or task scheduler.

```gsx
<Loading fallback={<p role="status">Loading details…</p>}>
    <Panel input={input} />
</Loading>
```

The child owns its async signals. Synchronous props may come from its parent.
The compiler starts eligible child/sibling work eagerly, holds the child's
initial content until all its bounded fields are ready and publishes its
static fallback meanwhile. Revealing content retains the same child owner,
generation and source state. Synchronous/zero-field children need no fallback.

After first readiness, input changes and `refresh(result)` retain the last
coherent content. Related writes and results publish together. Independent
siblings and shell state can continue. Loading is not an error handler: a
failed refresh retains ready content with the existing diagnostic outcome;
first failure leaves fallback until its owner is removed/recreated. The
already-supported explicit retry works for a visible ready async signal.

## Conditional ownership

A Show child may return Loading. Loading may also contain a direct Show child.
The outer Loading lifetime is retained: an initially hidden child settles to an
empty nested range, while an initially visible child uses the ordinary fallback
until first readiness. Making a hidden child visible starts work without
flashing fallback or rendering a zero-valued child. Closing cancels exclusive
tasks and rejects stale results; reopening starts fresh child work without
remounting the outer boundary. Reveal itself does not create a new generation.
When a failed child branch is removed, its Error latch is retired conservatively
only when all fields owned by that boundary are gone; unrelated sibling failures remain latched.
Event dispatch, bindings and effects cannot target hidden content; the DOM range
is placed before its first effect.

The ordinary slice accepts up to eight Loading boundaries, including nested scopes, each with
exactly one component or supported direct-boundary/Show child and static intrinsic HTML as fallback. Child-owned
async values can feed static descendants. Async values read from outside the
boundary, reactive/async fallbacks, For inside
Loading, dynamic heads and `on`/reset controls are explicitly rejected. This
conservative readiness scope includes all child fields, not only expressions
currently read by the DOM. Without Reveal composition, bounds remain eight async signals and eight Loading boundaries;
the existing Reveal composition raises those two boundary limits to sixteen. The other bounds remain 63 fields and 64
reserved component instances per page. Each field belongs to its nearest Loading scope; nested fields do not hold the outer first reveal.

### Pure static component fallbacks

Normal async-view Loading also accepts a bounded pure component or fragment as
its fallback:

```gsx
fn Pending() {
    return <div role="status"><span>Please wait…</span><p>Loading details.</p></div>;
}

<Loading fallback={<Pending />}>
    <Panel input={input} />
</Loading>
```

The fallback component may declare literal `i64`, `bool` or bounded
`string` props; it must have no declarations, signals, effects, callbacks, refs,
context or async work. A fallback invocation supplies those props with literals,
or forwards a literal prop from its pure parent. A pure fallback may also declare
`children: Children` and project one static nested-markup tree (or an explicit
markup-valued `children` prop); an empty `<></>` default remains optional. Nested
pure components and fragments are expanded into the existing intrinsic markup AST, so this form creates no owner,
state field, binding, event, effect or resumable metadata. Intrinsic tags,
attributes, escaping and HTML policy remain governed by ordinary lowering;
string props may substitute text interpolations and string attributes. Children
projection is static-only. Pure wrappers may forward `{children}` and declared
literal props in child text/string attributes. References resolve in the pure
caller before receiving-component props are introduced, so a same-name prop
cannot capture that text. Incoming owner/runtime expressions remain rejected,
as do duplicate nested-plus-attribute placement, unused required Children,
callbacks, controls, record/enum/helper-call/dynamic values and nonempty defaults.
Expansion is bounded to 4096 expanded nodes, 256 KiB of literal source-markup accounting and 32
component levels. Children prevalidation also visits at most 4096 AST nodes with
a 256-level markup bound; cycles, unsupported props/children, control components and
impure definitions fail with source-located diagnostics. Existing intrinsic-only
fallbacks retain their prior depth contract.

Only trees with caller references need the extra compile-time expansion pass;
literal-only trees retain their prior path. Forwarded work counts against the
same expansion budgets. Native/O2 and Chromium/Firefox checks compare the actual
component output/State with an independently inlined fallback and exercise
literal shadowing, caller-capture rejection and ordinary component reuse.

Literal string props are capped at 256 UTF-8 bytes.

The implementation reuses Gandr's existing AST, component declarations and
intrinsic HTML escaping. The Awesome Goose and Goose Index catalogs were
checked for a compatible static component-expansion/ownership adapter; no fit
was established, so no dependency or alternate AST library was adopted.

This applies only to normal async-view Loading. Stream-output Loading remains
intrinsic-only, and Errored fallback components retain their typed
`(error: FailureInfo, reset: fn())` contract. SSR/resumption remains
completed-image-only: a fallback is not a pending-work handoff or streaming SSR.

## State and publication

The generated owner retains canonical typed jobs, cancellation/draining and
coherent lanes. Initial lanes separate the boundary fields from the shell.
A new boundary's unfinished fields can remain held while its shell/fallback
publishes; a ready boundary remains part of ordinary coherent refresh lanes.
Hidden first reveals also check queued source dependencies before publication.
The job-draining code services an earlier newly reusable slot before returning
a later sibling's work, preserving its wakeup in both existing owner profiles.

Manifest format 7, `async-view-loading-v1`, componentOwnership 3 and the
`loading-boundaries-v1` schema marker distinguish the image contract. Metadata
records range/branch/instance IDs, fields and dependencies. Loading range IDs
follow Show range IDs; generated Goose selects replacement, while the existing
browser bridge performs only mechanical range operations. Older non-Loading
profiles retain formats 5/6.

`renderable(state)` permits a well-formed fallback view. `valid(state)` requires
every active field and active boundary's content to be complete. Native SSR
still waits for completed data and only completed images can resume. Completed
hidden/visible states resume without refetch or DOM rewrites. A pending fallback
image cannot resume; this does not implement streaming SSR, socket transfer or
a pending-work handoff. B020 remains separate.

## Review and verification

Source: [Loading.gsx](../../examples/async/Loading.gsx).
Pure fallback source: [StaticLoadingFallback.gsx](../../examples/async/StaticLoadingFallback.gsx).
Build: `python3 scripts/build-loading.py`.
Focused checks: `npm test -- --loading-only`.
Pure fallback checks: [static_loading_fallback.py](../../tests/static_loading_fallback.py) and
[static_loading_fallback.mjs](../../tests/static_loading_fallback.mjs).
Publication checks: `node tests/loading_browser.mjs` against the preview on 5575.
The full suite and broad integration sweeps remain deferred for user review.
Native ASan/UBSan uses disabled LeakSanitizer, with no leak-free claim.

The [Learn guide](http://localhost:5575/docs/concepts/loading),
[Reference](http://localhost:5575/docs/reference/loading) and
[live example](http://localhost:5575/examples/loading) form one review increment.

Solid's [Loading reference](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/)
and [2.0 migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md)
were rechecked December 11. They inform first readiness and retained refresh;
the prose and bounded Goose implementation here are Gandr's, not copied Solid
implementation. `on`, `isPending`, Errored and Reveal are not
implied by this slice.

Focused review evidence: [source/artifact/test packet](../../results/batches/loading-20261212T043233Z/manifest.json).
Twenty-three lifecycle cases pass on native/Wasm and under ASan/UBSan; 15 CLI
checks, nine Wasm/resumption checks and 18 Chromium/Firefox publication checks
pass. Existing conditional/static ownership checks also pass. The markup-valued
fallback formatter correction has 30 native/sanitized checks and seven compiler
equivalence profiles; editor checks pass. Full suite remains deferred.

## Nested readiness

[NestedLoading.gsx](../../examples/async/NestedLoading.gsx) is the actual compiled
source for `/examples/nested-loading`. Outer and inner requests start eagerly,
even while only the outer fallback exists. Outer fields belong to the outer
scope; inner fields belong to the nearest inner scope. When outer work finishes
first, it reveals its shell with the inner fallback. If the inner finishes first,
its result is retained behind the outer fallback and appears directly when the
outer reveals. No extra lifetime or refetch is created by either reveal.

Event/binding/effect visibility requires every enclosing boundary to be visible.
A hidden inner completion therefore produces no DOM writes or effects. Range
materialization is tracked separately from logical readiness: an inner range
does not exist until its ancestors' content is visible. Revealing the outer
serializes its current subtree once; it does not issue a second inner placement.
Zero-field synchronous wrappers reveal immediately. Scope membership is restored
after lowering a nested child, including for later siblings.

Initial publication lanes use disjoint nearest-scope field masks. Once ready,
shared-source refresh still holds all related fields/results coherently. Show
removal cancels both scopes; remount resets readiness and generations. Bounds,
static fallback restrictions and native completed-only resumption still apply.

Nested programs use manifest format 8, `async-view-loading-v2`, ownership 4 and
the additional `nested-loading-v1` schema marker. Boundary metadata includes
`parent` and the enclosing `ancestors` bitmask. Flat programs keep format 7;
non-Loading programs keep formats 5/6. Images are not interchangeable.

Focused checks: `python3 tests/nested_loading.py --sanitize`, followed by
`node tests/nested_loading.mjs`. This adds 13 lifecycle cases on native/Wasm and
ASan/UBSan, including three levels, zero-field wrappers, both completion orders,
independent siblings, queued inputs, retained refresh and cancellation. Browser
publication verifies materialized ranges and DOM-before-effects.

Further B005 work remains partial: external async props, richer fallback
ownership, on/reset/pending indicators and Errored/Reveal. B020 streaming is
separate. Full suite remains deferred.

Current nested/CSS review evidence: [source, artifacts and focused checks](../../results/batches/nested-loading-css-20261212T061942Z/manifest.json). Sixteen nested browser checks and four CSS Source checks pass in Chromium/Firefox; the existing 18 flat browser checks also pass.

## B129–B132 composition extension

The restrictions above describe the original increment. Direct Loading/Loading,
Loading/Reveal, Loading/Errored and Errored/Reveal composition now follow
[the checked composition contract](boundary-composition.md). A handled error
counts as output only within its scope; unrelated data still gates readiness.
The original format-13 / ownership-9 composition milestone used one Errored
per page. Current bounded profiles additionally support nested error scopes,
typed server-function failures and direct Show children. Runtime-sized For
membership, fallback escalation and streaming remain unsupported.


### Signed integer literal boundary — December24

Pure fallback integer props accept the full signed `i64` range. The compiler
parses the complete negative literal with pinned Goose `parse_int` rather than
first requiring its positive magnitude to fit, so `-9223372036854775808` is valid.
The corresponding ordinary GSX and standalone async paths use the same signed
validation without changing existing ordinary negative emission. Native and
executed-Wasm probes render the actual minimum in a pending Loading fallback;
invalid boundaries preserve prior generated outputs. This adds no state or
owner metadata and does not permit dynamic fallback props. Evidence:
`tests/signed_i64_literals.py`.

Static projection evidence: [source viewer](/learn/examples/static-loading-children),
`tests/static_loading_children.py` and its Chromium/Firefox companion. Initial
and ready frames are validated; pending snapshots compare rendering/state bytes
and are not used as resumable images. Both Goose directories were rechecked;
no compiler projection package was found, so reuse the existing AST/COW lowerer
and bounds. No external source, license or compatibility claim is inferred.
