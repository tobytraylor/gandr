---
title: "Loading / Gandr reference"
description: "The first bounded readiness boundary for compiler-owned async children."
eyebrow: "COMPONENT REFERENCE"
---

# Loading

Show a static fallback before first readiness and retain ready content during refresh.

## Syntax

```gsx
<Loading fallback={<p role="status">Loading details…</p>}>
    <Panel input={input} />
</Loading>
```

`fallback` is required. It may be static intrinsic HTML (literal text and
string attributes) or a pure component/fragment containing only static
intrinsic markup. Fallback components may declare literal `i64`, `bool` or
bounded `string` props; they cannot declare signals, effects,
callbacks, refs, context or async work; nested pure components are expanded at
compile time and create no owner, state field, binding, event, effect or
resumable metadata. A fallback component may additionally declare `children:
Children` for one static nested-markup projection (or an explicit markup-valued
`children` prop); empty `<></>` defaults may remain unused. Pure fallback wrappers
may forward Children and declared literal props through child text/string
attributes. These resolve in the caller before callee props enter scope, so
there is no runtime closure or same-name capture. Incoming owner/runtime
expressions remain rejected. There is exactly one child: a component or a direct Show,
Loading, Reveal or Errored boundary. The async-view compiler
selects the Loading profile automatically; no new compiler flag is needed.

Pure component expansion is bounded to 4096 expanded nodes, 256 KiB of literal
source-markup accounting and 32 component levels. This accounting bounds the
source text represented by the expansion; it is not an exact escaped-HTML byte
limit. Cycles, dynamic/composite/helper/record/enum/scalar-default values,
control components and impure definitions are rejected with source-located
diagnostics. Duplicate Children placement, unused required Children, callbacks,
controls and nonempty Children defaults are also rejected. String props may substitute text interpolations and string
attributes; ordinary intrinsic HTML validation, escaping and attribute policy
remain unchanged.

Literal string props are capped at 256 UTF-8 bytes; values are copied into the
expanded static markup and do not become runtime bindings.

Invalid fallback props and child shapes report the authored source location,
including components loaded from a dotted import.

## Readiness and refresh

The child owns its async signals and receives synchronous parent props. Its
eligible work starts eagerly. All fields assigned to this nearest boundary must
be ready before content replaces the fallback. Nested Loading owns its fields
separately, allowing outer content to reveal with an inner fallback. This conservative scope does
not reduce readiness to only the values read by individual bindings.

Reveal retains the same owner, local state and generation. Hidden content
cannot receive events or run visible effects. The DOM is placed before its
first effect. After first readiness, changing inputs or `refresh(result)`
retains the committed content until related values can publish coherently.
An independently changing sibling may publish separately.

Loading is not an error handler. Failed refreshes retain ready content with
existing diagnostics; a first-readiness failure leaves fallback. Existing
explicit refresh/retry works on a visible ready async signal. A separate bounded [Errored boundary](errored.md) supplies typed fallback/retry; general domain/local recovery is outside this profile.

## Conditional composition

A Loading boundary may contain a direct Show child. Its outer boundary lifetime
is retained: an initially hidden child settles to an empty range, a later
pending mount does not flash fallback or render a zero-valued child, and a
ready child publishes normally. Hiding cancels exclusive work and rejects
stale results; showing again starts fresh child work without remounting the
outer boundary. A component selected by Show may also return Loading, with the
usual branch-generation reset.

The current slice rejects For inside Loading, async values
passed from outside the boundary, dynamic head declarations and `on`/reset
props. Stream-output Loading remains intrinsic-only, and Errored fallbacks keep
their typed error/reset contract. It supports up to sixteen boundaries,
eight boundaries and eight async signals without Reveal; existing Reveal
composition permits up to sixteen of each. The other bounds remain 63 fields and
64 component instances per page. Static synchronous children need no fallback.

## Nested boundaries

Each field belongs to its nearest boundary. Eligible nested work starts before
ancestor content is visible. Inner readiness can settle behind an outer fallback;
visible events, bindings and effects require all enclosing content to be visible.
Outer reveal inserts the current subtree once, including either the inner
fallback or its completed content. No new owner generation is created by reveal.

Zero-field synchronous wrappers reveal immediately. Shared-source refresh retains
coherent ready values across nested scopes. Removing a Show ancestor cancels all
its owned work; remount resets both readiness and generations. See the
[nested example](../../examples/async/NestedLoading.gsx).

## Server and browser

Native initial SSR waits for completed data. Only completed images resume;
their boundary content and generations are retained without initial DOM
rewrites or refetch. A pending fallback image is rejected. This slice adds no
streaming response or pending-work handoff.

Flat Loading uses manifest format 7, `async-view-loading-v1`, ownership 3.
Nested Loading uses format 8, `async-view-loading-v2`, ownership 4 and explicit
parent/ancestor metadata. Existing non-Loading formats 5/6 remain separate.

See the [live example](../../examples/async/Loading.gsx) and
[pure static fallback example](/learn/examples/static-loading-fallback),
[literal-prop fallback example](/learn/examples/static-loading-props),
native/Wasm fallback proof (`tests/static_loading_fallback.py`) and
browser/Wasm companion (`tests/static_loading_fallback.mjs`), and
literal-prop proof (`tests/static_loading_props.py`) with its
browser companion (`tests/static_loading_props.mjs`), and
[Learn guide](../learn/concepts/loading.md). The first-readiness and retained-refresh
behavior follows the guidance of
[Solid's Loading reference](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/);
this page documents Gandr's bounded contract rather than copied implementation.

## Internal failure state

The task runtime provides per-job owned failure records and scoped reset capabilities,
used by both generated async-owner profiles. This does not change Loading into
an error boundary or make an unhandled initial failed native image resumable. See the
[runtime example](../../examples/async/FailureRecovery.goose). For typed failure rendering and
scoped retry, see the bounded [Errored reference](errored.md).

## Direct composition

Loading accepts a component or a direct Show/Loading/Reveal/Errored child. A handled
error counts as output only for data inside its scope; other data remains
required. Reveal can coordinate a Loading that contains Errored, and Errored
can wrap a whole Reveal. Direct Reveal members remain Loading/Show/Reveal. Error
composition has a separate format-13 profile; older profile formats remain.
One Errored, static membership and the existing bounds apply. For, nested
error escalation, rich/domain server errors and streaming remain unsupported. Existing coarse server-function failures now compose with these boundaries; see the [server-function contract](server-boundaries.md). See
[Composing async boundaries](../learn/concepts/boundary-composition.md) for the actual
examples, retry behavior and checked scope.
