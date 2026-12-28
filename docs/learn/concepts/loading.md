---
title: "First readiness and refresh / Gandr"
description: "Show a fallback for a new async child, then keep its ready content during refresh."
eyebrow: "CONCEPTS"
---

# First readiness and refresh

A Loading boundary gives a new child somewhere to wait without replacing content that is already ready.

Start with [Boundaries](boundaries.md) for how readiness, failure and reveal
order fit together.

## Give the waiting child a fallback

An async signal still receives the result of an ordinary async function. Add a
[`Loading`](../../reference/loading.md) boundary around the component that owns that signal:

```gsx
<Loading fallback={<p role="status">Loading details…</p>}>
    <Panel input={input} />
</Loading>
```

The fallback is available before the result. `Panel` starts eligible work
immediately; reading the fallback does not start the work. Its siblings can
start their work too. When the child's fields are ready, Gandr replaces the
fallback with coherent content from the same child instance.

The [complete source example](../../../examples/async/Loading.gsx) has an on-demand panel and an
independent sibling. Select Preview, then **Open details** to see a new lifetime
go through first readiness. The example's function, `loadPair`, starts two
independent requests through the existing owned-task machinery.

## Refresh keeps the ready content

After first readiness, updating the panel or selecting **Refresh this panel**
keeps its current DOM visible. The new local value and async result publish
together. There is no separate author-written loading flag to synchronize.

Use **Update shared input** to see two dependent panels start work together
and publish coherently. **Update shell** and an unrelated sibling remain
usable while another child waits. A failed refresh retains the previous
content; the diagnostic host reports the failure. Loading does not supply an
error fallback.

## Closing a child ends its lifetime

**Close details** removes both its boundary and child, cancelling exclusively
owned work. Old results/events cannot update a later child at that slot.
Opening it again resets local state and first readiness. Switching from a
fallback to content does not reset that state or create a new generation.

## Nest independent readiness scopes

The [nested example](../../../examples/async/NestedLoading.gsx) puts an inner Loading inside an
async outer component. Both components start their requests immediately. The
outer boundary waits only for its own fields; the inner boundary owns its wait.

If outer work finishes first, its content appears with the inner fallback.
If inner work finishes first, its result waits behind the outer fallback and
appears directly when the outer content is ready. Hidden inner content cannot
receive events or run effects. A synchronous wrapper needs no fallback flash.

After both are ready, **Update shared input** keeps both current results visible
until their replacement can publish together. Closing the enclosing Show cancels
both scopes; reopening creates fresh lifetimes.

## Native rendering and current limits

The native server waits for complete initial data. Its completed image resumes
in Wasm without refetching or rewriting the initial DOM. The visible fallback
in this example belongs to a newly mounted browser child. Pending images cannot
resume; streaming SSR and pending-work transfer are outside this profile.

This bounded profile accepts one component or direct Show/Loading/Reveal/Errored child, compile-time static fallback markup
and up to eight boundaries, including nesting. The async signal belongs in the child;
passing an unresolved async value from outside is not supported yet. Loading
can be returned by a Show child. For inside Loading,
reactive fallback components, `on`/reset and pending indicators
are outside this profile. A bounded Errored supplies failure UI and composes with Loading/Reveal.
See [Composing async boundaries](boundary-composition.md). Read the [Reference](../../reference/loading.md) for exact rules.

The first-readiness/retained-refresh distinction is informed by
[Solid 2's Loading reference](https://docs.solidjs.com/reference/solid-js/components-jsx/loading/).
That is the source of the reference concept; this is Gandr's own explanation
and bounded implementation.

## Failure groundwork

The [owned failure example](../../../examples/async/FailureRecovery.goose) shows the current
ordinary-Goose runtime foundation with verified terminal output. Generated async
jobs use those same owned records and generation-checked reset capabilities.
This is internal lifecycle machinery: Loading still supplies no error view or
retry button. Use the separate [Errored boundary](errored.md) for the implemented typed fallback and scoped reset UI.

## Compose a fallback without creating another owner

The [static fallback walkthrough](/learn/examples/static-loading-fallback)
starts with a pure `Pending` component. Its markup is expanded at compile time;
it does not own a second set of signals, events or async work. The component
inside Loading still owns the request and the content lifetime.

Add [literal props](/learn/examples/static-loading-fallback#static-loading-props)
when the waiting message needs text, a count or a boolean. The values must be
supported compile-time literals or declared literal forwarding; reading live
caller state is a different operation and is rejected here.

Then add [Children](/learn/examples/static-loading-fallback#static-loading-children)
for static caller-supplied markup. Forwarded content resolves in the caller's
literal environment before receiving props can shadow it. The source shows
nested markup, explicit Children and an empty default. The same size/depth and
purity bounds apply throughout; this is not a runtime child slot or an
interactive fallback component.
