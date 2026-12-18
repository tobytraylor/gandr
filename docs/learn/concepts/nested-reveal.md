---
title: "Nested Reveal groups / Gandr"
description: "Compose eager async work with outer release and inner local ordering."
eyebrow: "ASYNC CONCEPT"
---

# Nested Reveal groups

A nested group participates as one outer slot, then follows its own order.

## One composite slot

A direct nested Reveal is one slot in its parent's order. Its requests start
immediately with every sibling. Ready inner content stays on its fallback until
the outer group permits that slot to reveal. Once permitted, the inner policy
controls which of its items appear. The policy changes visibility, not dispatch.

The [running nested example](../../../examples/async/NestedReveal.gsx) has three independently
resettable sections. This is its actual compiled source:

<!-- gandr:example {"ref":"ExampleNestedRevealPlayer"} -->

**`examples/async/NestedReveal.gsx`**

```gsx
// Every item starts immediately; an inner Reveal is one slot in the outer order.
fn Panel(id: i64, run: i64, group: i64) {
    signal result = loadItem(id, run, group);
    effect(result) { value => print("nested-item=", value); }
    return (
        <article>
            <h3>Item {id}</h3>
            <p>{itemDelay(id)} ms</p>
            <p>Ready: {result}</p>
        </article>
    );
}

fn Ordered(run: i64) {
    return (
        <Reveal order="sequential">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={1} />
            </Loading>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={1} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={1} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={1} />
            </Loading>
        </Reveal>
    );
}

fn Together(run: i64) {
    return (
        <Reveal order="together">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={2} />
            </Loading>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={2} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={2} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={2} />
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
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={3} />
            </Loading>
            <Reveal order="natural">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={3} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={3} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={3} />
            </Loading>
        </Reveal>
    );
}

fn App() {
    signal orderedRun = 1;
    signal togetherRun = 1;
    signal naturalRun = 1;
    return (
        <main>
            <h1>Nested Reveal groups</h1>
            <p>Items 2 and 3 form one composite slot. Every request starts immediately.</p>
            <section>
                <header>
                    <h2>Sequential → sequential</h2>
                    <button
                        onClick={() => orderedRun++}
                    >Reset sequential</button>
                </header>
                <p>Item 1 appears first. Item 3 waits behind the slower item 2, then items 2, 3 and 4 appear together.</p>
                <div role="group">
                    <Show when={orderedRun} keyed={true}>
                        <Ordered run={orderedRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Together → sequential</h2>
                    <button
                        onClick={() => togetherRun++}
                    >Reset together</button>
                </header>
                <p>All four items appear together when the slowest item is ready. The boxes stay in 1, 2, 3, 4 order.</p>
                <div role="group">
                    <Show when={togetherRun} keyed={true}>
                        <Together run={togetherRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Natural → natural</h2>
                    <button onClick={() => naturalRun++}>Reset natural</button>
                </header>
                <p>Each item appears as soon as it arrives: 3, then 4, then 1, then 2. The boxes keep their 1, 2, 3, 4 positions.</p>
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

## Sequential waits before and after the inner group

Choose Preview, then **Reset sequential**. Item 1 appears first. The inner
group is also sequential, with item 2 before item 3, so the fast item 3 waits
for the slower item 2. Once item 2 is ready, items 2, 3 and 4 appear together.
The outer group holds item 4 until the whole inner group completes.

All three sections keep the same 1, 2, 3, 4 input order and use the same item delays.
An inner natural group would permit item 3 to appear alongside item 1; this
example deliberately uses sequential order at both levels instead.

## Together waits for this inner first item

Choose **Reset together**. The inner sequential group starts with the slowest
item, item 2. Its first content is therefore unavailable until item 2 is ready.
At that point all four items are ready, and the outer together group releases
them at once. The boxes remain in 1, 2, 3, 4 order throughout the replay.

This does not change together's minimal-readiness rule. With an inner group
whose first content is available earlier, the outer could release earlier
while the inner tail is outside this profile. The policy fixtures cover that behavior.

## Natural reveals in arrival order

Choose **Reset natural**. Neither outer nor inner natural order holds a ready
item. Item 3 appears first at 0.5 seconds, item 4 at 1 second, item 1 at
2 seconds and item 2 at 4 seconds. Each appears in its original numbered box;
arrival order controls visibility, while positions stay in 1, 2, 3, 4 order.

The inner threshold depends on its policy:

| Inner policy | First visible content is available when |
| --- | --- |
| Sequential | Its first slot is minimally ready |
| Together | Every direct slot is minimally ready |
| Natural | Any direct slot is minimally ready |

A direct Loading slot is minimally ready when its own required data is ready.
A nested Loading inside its content may keep showing its own fallback.

## Fallbacks and scope

Collapsed sequential tails hide later composite slots, including their inner
fallbacks. The composite at the frontier follows its own fallback policy; a
natural inner group may show more than one pending fallback there.

Loading starts a new readiness scope. A Reveal inside a Loading child's content
does not register as another direct slot in the outer group or delay that
outer group's release. Its DOM and effects still wait for the enclosing Loading
content to become visible.

Reset renews the selected group's lifetime, cancels pending work and rejects
old completions. Ready content remains visible during ordinary refresh. Neither
behavior turns the ordering policy into a new task scheduler.

## Current limits

This slice accepts direct Loading or Reveal children. Static component wrappers
around individual slots are not discovered automatically. There are at most
eight total groups, sixteen Loading boundaries and sixteen async signals, with
one to eight direct slots per group. Membership and policy are static.
Errored composition, dynamic registration and streaming SSR are outside this profile.

See the [Reveal reference](../../reference/reveal.md) and the simpler
[three-policy comparison](../../../examples/async/Reveal.gsx). This implementation takes guidance from
[Solid's current Reveal reference](https://docs.solidjs.com/reference/solid-js/components-jsx/reveal/);
these examples and this explanation describe Gandr's own bounded implementation.
