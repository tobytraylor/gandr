---
title: "Composing async boundaries / Gandr"
description: "Compose direct Loading, Errored and Reveal boundaries over owned async work."
eyebrow: "ASYNC CONCEPT"
---

# Composing async boundaries

Readiness, handled failure and visible order work together without a new task model.

## Nest boundaries directly

Loading can contain Loading, Reveal or Errored directly. Errored can contain a
normal component, Loading or Reveal. No empty helper component is needed simply
to make one built-in boundary a child of another. Ordinary component ownership
still belongs to the components that own signals and work.

<!-- gandr:example {"ref":"ExampleBoundaryChildrenPlayer"} -->

**`examples/async/BoundaryChildren.gsx`**

```gsx
// Boundaries compose directly. No helper component is needed just to nest them.
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <h1>Direct boundary children</h1>
            <p>The outer boundaries have no data of their own. Their shell appears immediately while the leaf panels load.</p>
            <Loading
                fallback={
                    <p role="status">Outer shell pending…</p>
                }
            >
                <Reveal order="natural">
                    <Loading
                        fallback={
                            <p role="status">Wrapper pending…</p>
                        }
                    >
                        <Loading
                            fallback={
                                <p role="status">First panel pending…</p>
                            }
                        >
                            <Panel input={input} />
                        </Loading>
                    </Loading>
                    <Loading
                        fallback={
                            <p role="status">Second panel pending…</p>
                        }
                    >
                        <Panel input={input + 10} />
                    </Loading>
                </Reveal>
            </Loading>
            <button onClick={() => input++}>Update both panels</button>
        </main>
    );
}
```
<!-- /gandr:example -->

The outer wrappers above have no data of their own. They can show their shell
immediately, including a nested pending fallback. Only the nearest leaf boundary
waits for its own data. Every eligible request starts eagerly.

The [running example](../../../examples/async/BoundaryChildren.gsx) resumes completed native SSR.
Use Update both panels to see coherent retained refresh. Initial pending shells
are exercised by native/Wasm tests; they are not streamed to the browser here.

## A handled error is output

A Loading around Errored must not wait forever after guarded data fails. The
safe error fallback is renderable output, so the surrounding Loading can reveal
it even though the failed data itself never becomes ready.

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

In the [live example](../../../examples/async/LoadingErrored.gsx), Fail guarded panel chooses a
persistently failing input. Try again retries that same input; Use working input
repairs it. The error stays visible during retry. Guarded local state survives,
and the independent sibling keeps its own lifetime and DOM.

If a Loading also contains normal work outside the Errored scope, that work
must still become ready. A handled error only replaces requirements inside its
own scope. An error fallback hidden behind an ancestor cannot receive reset
commands before its range becomes visible.

## Reveal still controls the slot

Reveal coordinates direct Loading or nested Reveal members. Put the error
boundary inside a Loading slot when its handled error should participate in
that ordering. A bare Errored is not a registered Reveal slot.

<!-- gandr:example {"ref":"ExampleRevealErroredPlayer"} -->

**`examples/async/RevealErrored.gsx`**

```gsx
fn Failure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>First panel failed: {error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}
fn App() {
    signal input = 3;
    signal sibling = 13;
    return (
        <main>
            <h1>Reveal with handled failure</h1>
            <p>An error fallback is ready output for its Loading slot. Reveal still controls when that slot becomes visible.</p>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <p role="status">First panel pending…</p>
                    }
                >
                    <Errored fallback={Failure}>
                        <Panel input={input} />
                    </Errored>
                </Loading>
                <Loading
                    fallback={
                        <p role="status">Second panel pending…</p>
                    }
                >
                    <Panel input={sibling} />
                </Loading>
            </Reveal>
            <button onClick={() => input = -1}>Fail first panel</button>
            <button onClick={() => input = 3}>Use working input</button>
            <button onClick={() => sibling++}>Update sibling</button>
            <a
                href="/reveal-errored/error"
            >Open completed initial-error response</a>
        </main>
    );
}
```
<!-- /gandr:example -->

A failed slot has ready error output. Sequential releases it at its frontier;
together waits for every slot's first output; natural releases it independently.
Ready hidden errors cannot run reset handlers. Once released, retry retains the
fallback and does not restart first-reveal ordering. A failed retry gets a fresh
fallback generation, so old reset events cannot revive it.

An Errored can also surround an entire Reveal group. Then its failure replaces
the whole guarded group and cancels exclusively owned work inside that scope.
Retry retains the outer fallback until coherent recovery. It does not cancel
work outside the error scope.

The [running Reveal/error example](../../../examples/async/RevealErrored.gsx) and its initial-error
response demonstrate native safe-error resumption and client recovery. Ordering
before first readiness is checked against native/Wasm owners; pending task or
socket state is not transferred into the browser.

## Current scope and verification

One Errored boundary per page, static membership and the existing bounded task
profiles remain the scope. Show/For on an error page, nested error escalation,
general local recovery, rich/domain server-function errors and streaming remain open.
The existing coarse RPC failure model now integrates with these boundaries; see
[Full-stack async UI](../building/full-stack-boundaries.md).
Error-composition programs use a distinct manifest/schema so native and Wasm
agree on ancestor visibility and safe completed error state.

Each source above is the actual compiler input. Checked example receipts tie
the declared source/helper footprint, generated artifacts and observed native,
Wasm and Chromium/Firefox checks together. This extends selected documentation-testing coverage;
it is not a claim that all historical examples or documentation are verified.

Read the [Loading reference](../../reference/loading.md),
[Errored reference](../../reference/errored.md) and [Reveal reference](../../reference/reveal.md).
The design follows [Solid's current Errored](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/)
and [Reveal](https://docs.solidjs.com/reference/solid-js/components-jsx/reveal/) APIs;
this page describes Gandr's bounded implementation in its own words.
