---
title: "Errored boundaries"
description: "Typed, local recovery for a failed async child."
eyebrow: "ASYNC CONCEPT"
---

# Errored

Keep failure state local, expose only a safe FailureInfo value, and make retry an explicit boundary action.

The [Boundaries overview](boundaries.md) explains where failure handling belongs
alongside loading and reveal order.

## The shape

An [`Errored`](../../reference/errored.md) boundary wraps one async child and names a typed fallback:

<!-- gandr:example {"ref":"ExampleErroredPlayer"} -->

**`examples/async/Errored.gsx`**

```gsx
// First Errored boundary slice: one async child, a typed named fallback and
// an explicit reset action. The boundary owns the failure image; cancellation
// and disposal are not rendered as failures.
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Could not load the panel: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}

fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    effect(result) { value => print("panel=", value); }
    return (
        <article>
            <h2>Panel</h2>
            <p>Input: {input}; local: {local}; result: {result}</p>
            <button onClick={() => local++}>Update panel</button>
            <button onClick={() => refresh(result)}>Refresh panel</button>
        </article>
    );
}

fn Waiting(input: i64) {
    return (
        <Loading
            fallback={
                <p role="status">Loading panel…</p>
            }
        >
            <Panel input={input} />
        </Loading>
    );
}

fn App() {
    signal input = 3;
    signal failOnly = 3;
    signal shell = 0;
    return (
        <main>
            <h1>Typed async failure recovery</h1>
            <section>
                <Errored fallback={Failure}>
                    <Waiting input={input + failOnly - 3} />
                </Errored>
            </section>
            <section>
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Panel input={input} />
                </Loading>
            </section>
            <button onClick={() => input++}>Change shared input</button>
            <button onClick={() => failOnly = -100}>Fail panel</button>
            <button onClick={() => shell++}>Update shell ({shell})</button>
            <button onClick={() => failOnly = 3}>Restore input</button>
        </main>
    );
}
```
<!-- /gandr:example -->

The fallback receives a bounded public `FailureInfo`; the internal task error,
origin and private diagnostics never cross the component boundary. `reset()` is
scoped to this boundary and attempt. It cannot be reused after recovery,
disposal or a newer attempt.

## Retained content and retry

While a visible child refresh is pending, the last coherent content remains
visible. If that attempt fails, the boundary replaces the subtree with the
fallback. A retry keeps the fallback visible until the new attempt succeeds;
success then reveals the new content and retains the component's local state
where its lifetime remains valid. Older completions cannot replace a newer
attempt. Independent siblings continue their own work.

The [Errored example](../../../examples/async/Errored.gsx) shows a typed fallback, a local signal,
an explicit retry and an independent sibling. Its live preview is served by
the native/Wasm async-view adapter at `/errored-boundaries`. **Fail panel** selects a persistently failing input. **Try again** retries it; **Restore input** repairs that input and starts recovery.

## Current boundary limits

Up to eight static error boundaries can share a page. It rejects
[`Show`](../../reference/show.md) and [`For`](../../reference/for.md) anywhere on the same page and arbitrary
fallback components, fallback declarations/effects, external async props and
fallback handlers other than `reset()`. Loading and Errored can nest in either
direction; a handled error counts as output only in its scope. Reveal can
coordinate that output or be guarded as a whole. See
[Composing async boundaries](boundary-composition.md).

Cancellation and disposal are lifecycle events, not application failures.
The boundary renders only safe projected failures; rich RPC errors, fallback-thrown
escalation and general recovery handlers are outside this profile. The
[nested recovery guide](nested-errored.md) explains nearest handling,
parent retries and independent sibling failures.
