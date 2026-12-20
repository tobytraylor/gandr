---
title: "Boundaries / Gandr"
description: "Choose what waits, what recovers, and when ready regions become visible."
eyebrow: "CONCEPTS"
---

# Boundaries

A slow request should not hide an unrelated panel. A failed panel should not
remove the controls needed to recover it. Boundaries let you choose which
region waits, which region shows an error, and which ready regions appear first.

This guide takes its conceptual guidance from
[SolidJS 2's Boundaries guide](https://docs.solidjs.com/concepts/boundaries/).
The explanation and source below describe Gandr's current implementation.

## Choose a boundary

- [`Loading`](../../reference/loading.md) shows a fallback while a region waits for its first ready content.
- [`Errored`](../../reference/errored.md) shows a typed failure fallback and provides a retry without replacing unrelated siblings.
- [`Reveal`](../../reference/reveal.md) controls when ready regions first become visible, without delaying their requests.

These decisions do not replace the async dependency graph. A component starts
eligible requests when its inputs are ready. Keeping its content hidden does
not prevent that work from progressing. Unselected conditional children are
not started speculatively.

## Loading: first results and later updates

A [`Loading`](../../reference/loading.md) fallback belongs around the region
that can wait. Keep navigation, input controls and unrelated content outside
that region. Use separate boundaries when two panels should appear independently.

Before first readiness, the boundary shows its static fallback. When its assigned
async fields are ready, it displays the child content. It can show that content
with another, nested boundary still waiting inside it.

After content has appeared, refreshing it keeps the committed content visible.
The replacement inputs, results and dependent values publish coherently. You do
not need a separate loading flag just to preserve the previous screen.

Read [First readiness and refresh](loading.md) for the mounting example and
[the reference](../../reference/loading.md) for accepted children and fallback syntax.

## Errored: local failure and retry

An [`Errored`](../../reference/errored.md) boundary handles supported async
failures in its guarded subtree. Its named fallback receives a
[`FailureInfo`](../../reference/errored.md#syntax) value and a scoped
[`reset()`](../../reference/errored.md#state-transitions) callback. The public
failure contains a bounded safe message, category and code.

Retry asks the guarded work again. The error fallback remains visible while
that attempt is pending. A successful attempt restores the content; another
failure keeps an error view. Changing an input can also start recovery.

Put a failure boundary around the smallest region that can recover as a unit.
Loading does not catch errors, and Errored does not provide a loading placeholder
by itself. They can wrap the same region. A handled error fallback counts as
renderable output, so an enclosing Loading can display it.

## Try loading and failure together

This example has one guarded panel and an independent sibling. The async
`loadPair` helper is defined in [Parallel.gsx](../../../examples/async/Parallel.gsx).
Both panels use it; only the first is guarded by an error boundary.

<!-- gandr:example {"ref":"ExampleLoadingErroredPlayer"} -->

**`examples/async/LoadingErrored.gsx`**

```gsx
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Panel failed: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}
fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update local</button>
            <button onClick={() => refresh(result)}>Refresh panel</button>
        </article>
    );
}
fn App() {
    signal input = 3;
    signal sibling = 13;
    return (
        <main>
            <h1>Loading around Errored</h1>
            <p>A handled failure is output. Loading shows the error fallback instead of waiting forever.</p>
            <section>
                <Loading
                    fallback={
                        <p role="status">Guarded panel pending…</p>
                    }
                >
                    <Errored fallback={Failure}>
                        <Panel input={input} />
                    </Errored>
                </Loading>
            </section>
            <section>
                <Loading
                    fallback={
                        <p role="status">Sibling pending…</p>
                    }
                >
                    <Panel input={sibling} />
                </Loading>
            </section>
            <button onClick={() => input = -1}>Fail guarded panel</button>
            <button onClick={() => input = 3}>Use working input</button>
            <button onClick={() => sibling++}>Update sibling</button>
        </main>
    );
}
```
<!-- /gandr:example -->

Select **Preview**, then **Fail guarded panel**. Only that panel switches to its
failure view. The sibling's **Update local** button still works. **Try again**
retries the same input; it cannot repair an input that is still invalid.
**Use working input** changes the input and allows the guarded panel to recover.

The preview starts from completed native rendering, so its first page load
already has results. These buttons exercise the browser's subsequent work.
See [Typed failure recovery](errored.md) and
[Composing async boundaries](boundary-composition.md) for more combinations.

## Reveal: visibility without serial requests

[`Reveal`](../../reference/reveal.md) groups direct Loading boundaries and
nested reveal groups. Its policy controls their first visibility, while their
eligible requests continue concurrently.

- `order="sequential"` (default) releases ready regions in source order. An earlier pending region holds later ones.
- `order="together"` releases the group when every direct slot has its first content.
- `order="natural"` shows each region when its own result is ready.

The [Reveal example](reveal.md) uses four items with delays of 2 seconds,
4 seconds, 0.5 seconds and 1 second. Natural shows items 3, 4, 1 and 2 as they
complete. Sequential shows item 1, then releases 2, 3 and 4 when item 2 finishes.
Together shows all four at once. Their positions stay in source order in every
mode; the policy changes visibility, not the DOM order or request start order.

For sequential groups, `collapsed={true}` suppresses the later waiting
fallbacks. It does not cancel those requests. After a region has appeared,
refresh retains its current content rather than replaying initial reveal order.

## Nesting changes what a region waits for

An inner Loading owns its own readiness wait. The outer region can appear with
that inner fallback still visible. Conversely, an inner result can finish while
its outer region remains hidden; it becomes visible when the outer region can
show it. Replacing a fallback keeps the same component state.

A direct nested Reveal is one slot in its enclosing group. Its own policy
controls its children within the enclosing group's permission. A Loading
boundary separates the membership of the reveal groups inside it.

Read [Nested reveal groups](nested-reveal.md) and
[Nested error recovery](nested-errored.md) for the supported combinations.

## Rendering and current scope

The ordinary async boundary examples resume completed native HTML and state
without repeating the initial reads. They do not transfer an unfinished request
into the browser. A loading boundary alone does not turn a route into a
streaming response. [Streaming initial HTML](../building/streaming.md) describes
the separate compiled streaming profile and its supported boundary combinations.

Gandr currently uses bounded, statically known boundary shapes. Loading fallbacks
are static intrinsic HTML; error fallbacks use the checked named-function shape;
reveal membership and policies are static. Async values belong in the guarded
child. Solid's reactive Loading `on` prop, arbitrary fallback behavior and
unrestricted dynamic boundary membership are not part of this contract.
Consult the [Loading](../../reference/loading.md),
[Errored](../../reference/errored.md) and [Reveal](../../reference/reveal.md)
references before combining a boundary with another rendering profile.
