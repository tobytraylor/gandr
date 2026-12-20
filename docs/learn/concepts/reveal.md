---
title: "Reveal ordering / Gandr"
description: "Start sibling work together and choose when ready content becomes visible."
eyebrow: "ASYNC CONCEPT"
---

# Reveal ordering

Let work run concurrently while keeping the order of visible results deliberate.

The [Boundaries overview](boundaries.md) introduces readiness, failure and visible
order before this guide explores the release policies.

## Start work together, release content deliberately

A Reveal group coordinates the first visibility of its direct Loading slots.
Every mounted slot still starts eligible work immediately. When a later result
finishes early, sequential order can hold its content until earlier slots are
ready. There is no waterfall of requests to arrange by hand.

This is the actual [running example](../../../examples/async/Reveal.gsx), not a copied snippet:

<!-- gandr:example {"ref":"ExampleRevealPlayer"} -->

**`examples/async/Reveal.gsx`**

```gsx
// Each section starts the same four requests; Reveal only controls visibility.
fn Item(id: i64, run: i64, group: i64) {
    signal result = loadItem(id, run, group);
    return (
        <article>
            <h3>Item {id}</h3>
            <p>{itemDelay(id)} ms</p>
            <p>Ready: {result}</p>
        </article>
    );
}

fn Together(run: i64) {
    return (
        <Reveal order="together">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={1} />
            </Loading>
        </Reveal>
    );
}

fn Sequential(run: i64) {
    return (
        <Reveal order="sequential">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={2} />
            </Loading>
        </Reveal>
    );
}

fn Natural(run: i64) {
    return (
        <Reveal order="natural">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={3} />
            </Loading>
        </Reveal>
    );
}

fn App() {
    signal togetherRun = 1;
    signal sequentialRun = 1;
    signal naturalRun = 1;
    return (
        <main>
            <h1>Same work. Different reveal order.</h1>
            <p>All four requests start together. Item 3 finishes first, then 4, 1 and 2.</p>
            <button
                onClick={
                    () => { togetherRun++; sequentialRun++; naturalRun++; }
                }
            >Reset all groups</button>
            <section>
                <header>
                    <h2>Together</h2>
                    <button
                        onClick={() => togetherRun++}
                    >Reset together</button>
                </header>
                <p>Wait until all four items are ready.</p>
                <div role="group">
                    <Show when={togetherRun} keyed={true}>
                        <Together run={togetherRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Sequential</h2>
                    <button
                        onClick={() => sequentialRun++}
                    >Reset sequential</button>
                </header>
                <p>Reveal in input order. Item 3 waits behind items 1 and 2.</p>
                <div role="group">
                    <Show when={sequentialRun} keyed={true}>
                        <Sequential run={sequentialRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Natural</h2>
                    <button onClick={() => naturalRun++}>Reset natural</button>
                </header>
                <p>Reveal each item as soon as it is ready.</p>
                <div role="group">
                    <Show when={naturalRun} keyed={true}>
                        <Natural run={naturalRun} />
                    </Show>
                </div>
            </section>
        </main>
    );
}
```
<!-- /gandr:example -->

Select Preview and **Reset all groups** to compare together, sequential and
natural side by side. Each section contains the same four items with delays of
2 seconds, 4 seconds, 0.5 seconds and 1 second. Item 3 completes first: natural shows it
immediately, sequential holds it behind items 1 and 2, and together waits for
all four. The four positions stay in input order in every section.

Each section also has its own Reset button. Resetting creates a new keyed Show
lifetime for that group, cancels its old pending work and clears only its four
slots. The other sections keep their DOM and results. The initial native page
is already complete; press Reset to watch the browser perform the work again.

## Choose a release policy

Sequential is the default: ready slots appear in source order. Together waits
until each direct slot has its own first content, then releases the group.
Natural allows each slot to appear independently; at the top level this has the
same visibility behavior as separate Loading boundaries.

Together does not wait for every deeply nested request. A direct slot may have
content that includes another Loading fallback. That nested boundary continues
its own work and can reveal later.

## Collapse the waiting tail

With sequential order, `collapsed={true}` shows the first waiting slot's fallback
and suppresses later fallback output. As the frontier advances, its next fallback
can appear even if that slot is still waiting. Collapsed is ignored for together
and natural order.

## Ready content stays during refresh

After a slot reveals, refreshing it keeps its current DOM and local state while
new data is pending. Reveal does not hide ready siblings again. Hidden initial
content cannot receive events or run visible effects; the DOM is placed before
those effects first run.

## Current scope

Policies are static props. Groups have direct Loading children and may be
mounted as a whole through Show. Direct nested Reveal and nested Loading work.
Single-error Loading/Reveal composition is covered by
[Composing async boundaries](boundary-composition.md). Keyed/dynamic
slot membership and nested error escalation are outside this profile. Native SSR
resumes completed images without fetching again; pending I/O is not transferred.

Read the [Reference](../../reference/reveal.md) for bounds. The policy takes guidance from
informed by [Solid 2's Reveal reference](https://docs.solidjs.com/reference/solid-js/components-jsx/reveal/);
this page explains Gandr's bounded implementation in its own words.

## Compose nested groups

A nested Reveal is one outer slot. Outer sequential order waits for that whole
slot before advancing; outer together order only needs each slot's first
visible content. The inner policy controls its children after outer release.
Read [Nested Reveal groups](nested-reveal.md) and run its three-section
example to see both rules.
