---
title: "latest / Gandr"
description: "Preview newer values in events and supported async controls."
eyebrow: "REACTIVITY REFERENCE"
---

# latest

Preview newer values while ordinary content retains its committed view.

## Purpose
In supported event expressions, latest(expression) evaluates a projection using queued source values. It does not update the committed view, the DOM or effects.

## Ordinary reads
An explicit source name on the right-hand side remains a committed read. Compound assignment targets and updater arguments use queued values. latest is the explicit way to request a queued projection rather than changing all read semantics.

## Async values
In the bounded async-view profile, `latest(...)` can read a generation-valid
ready async result while another owned result is still pending. If a result is
not ready in the current refresh, the last coherent published result is used as
the retained fallback. A pending initial view still rejects the event without
evaluating it, and stale completions cannot overwrite a newer generation.

An event preview does not start work, publish the view, or replace the ordinary
owner refresh path. Dynamic children and general async expression suspension
remain unsupported.

## Controlled UI previews

Private static async-view components also admit a direct `latest(signal)` or
`latest(memo)` in these control bindings:

- String `value` on supported text and number inputs.
- Boolean `checked` on supported checkbox/radio inputs.
- Boolean `disabled` on input, button, textarea and select elements.

Readonly scalar component props can forward the preview to such a binding. The
[actual example](../../examples/async_latest/Component.gsx) passes previewed text
and a derived boolean through a `Control` component. Queued source text can
update the input while ordinary content still holds its previous frame. A ready
async-derived boolean can update the control while another result is pending.

These bindings have their own equality-checked publisher. They do not publish
ordinary content or effects early. Pending replacements retain the last usable
value; an unavailable first value is never replaced with zero. Initial native
rendering still waits for a complete valid image before browser activation.

Use a named scalar signal or memo directly. Mixed expressions, arbitrary text or
attribute consumers, record paths and helper calls are rejected. This slice
excludes server functions/actions, streaming, collections, conditional/keyed/UI
boundaries, Children and refs. It does not provide general expression suspension.

The native/Wasm proof (`tests/async_latest.py`) also executes the generated
client through the browser bridge with a mocked DOM host and the native SSR
image. It covers ready fast/retained slow previews, queued source increments,
text/boolean control publication, readonly prop forwarding, superseded requests,
disposal and independent static children. Retired requests are cancelled before
their job storage is reused. This proof does not claim browser-engine coverage.

## Inspect a pending replacement

In the same private static async profile, `isPending(value)` can be a direct
rendered boolean or a readonly forwarded status. Its argument must name a
field-backed scalar source, async result or derived memo. A child component can
query a readonly reactive prop directly; an immutable Goose snapshot does not
carry that identity. The source example's `PendingStatus` component demonstrates
queries on all three kinds of value across a component boundary.

Pending means an affected source update has not yet been revealed. The old
usable value remains visible. Status stays true after one result becomes ready
if the owning coherent update still waits for another result, and clears when
that update publishes. An unchanged-input `refresh(result)` alone does not mark
the expression pending. This follows the
[Solid 2 pending-update distinction](https://docs.solidjs.com/reference/solid-js/reactivity/is-pending/).
The `affects` primitive is not implemented.

A separate equality-checked status publisher does not run ordinary effects or
publish held content. It uses the compiler's conservative dependency masks;
this is not general dynamic graph introspection. Initial native rendering still
waits for a complete image, so this helper does not supply a first value or make
`!isPending(value)` a readiness/error check. No `isReady`, `isLoading` or generic
error getter is provided.

This slice rejects query expressions in events, signal/let initializers,
effects and lifecycle bodies. Mixed expressions, function calls as arguments,
records, snapshots and nested preview/status queries are also rejected. The
static private-owner restrictions above apply; boundary/error settlement and
dynamic-row status are not covered. Existing action-profile `isPending(result)`
keeps its action-completion meaning; see [actions](actions.md).

## Examples
See [flush](flush.md) for publication and the [reactivity guide](../learn/concepts/reactivity.md) for the scheduling model.
The source-backed async example is
[AsyncLatest](../../examples/async_latest/Component.gsx), with a small
[JavaScript comparison](../../examples/async_latest/Comparison.js).

## Preview a partly completed refresh

The first button starts another refresh and reads the results that are ready
at that event turn. If the new fast result becomes ready before the slow result,
a later click can preview that fast value while retaining the last published
slow value. The second button also demonstrates that a queued source write
participates in a source-only derived value. These previews do not publish the
coherent async view early.

The component uses `loadPair` from the displayed shared functions file; its
capability adapter supplies the actual request. Compile it with `--async-view`,
`--functions examples/async/Parallel.gsx` and
`--support examples/async/signal-capabilities.goose`.

:::example ExampleAsyncLatestPlayer

The JavaScript controller shows explicit readiness flags, coherent published
fallback values and generation checks. It illustrates value selection only;
cancellation, error boundaries, queued signal writes and DOM integration are
still responsibilities of a reactive runtime or application.
