---
title: "Nested error recovery / Gandr"
description: "Keep failures and retry authority local to nested component scopes."
eyebrow: "ASYNC CONCEPT"
---

# Nested error recovery

Handle a failure at its nearest boundary while independent components keep working.

## Three independent scopes

The [live example](../../../examples/async/NestedErrored.gsx) has an outer group, an inner panel
and a sibling panel. Each has its own safe fallback and retry action. Their
requests start eagerly; the component tree determines failure ownership.
This is the actual compiled source:

<!-- gandr:example {"ref":"ExampleNestedErroredPlayer"} -->

**`examples/async/NestedErrored.gsx`**

```gsx
fn InnerFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Inner panel: {error.message}</p>
            <button onClick={() => reset()}>Retry inner</button>
        </div>
    );
}
fn OuterFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Outer panel: {error.message}</p>
            <button onClick={() => reset()}>Retry outer</button>
        </div>
    );
}
fn PeerFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>Sibling panel: {error.message}</p>
            <button onClick={() => reset()}>Retry sibling</button>
        </div>
    );
}
fn Inner(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h3>Inner panel</h3>
            <p>Result: {result}; local: {local}</p>
            <button onClick={() => local++}>Update inner</button>
        </article>
    );
}
fn Group(outer: i64, inner: i64) {
    signal result = loadPair(outer);
    return (
        <section>
            <h2>Outer result: {result}</h2>
            <Loading
                fallback={
                    <p role="status">Loading inner…</p>
                }
            >
                <Errored fallback={InnerFailure}>
                    <Inner input={inner} />
                </Errored>
            </Loading>
        </section>
    );
}
fn Peer(input: i64) {
    signal local = 0;
    signal result = loadPair(input);
    return (
        <article>
            <h2>Sibling panel</h2>
            <p>Result: {result}; local: {local}</p>
            <button onClick={() => local++}>Update sibling</button>
        </article>
    );
}
fn App() {
    signal outer = 3;
    signal inner = 13;
    signal peer = 23;
    return (
        <main>
            <h1>Nested error recovery</h1>
            <Errored fallback={OuterFailure}>
                <Loading
                    fallback={
                        <p role="status">Loading outer…</p>
                    }
                >
                    <Group outer={outer} inner={inner} />
                </Loading>
            </Errored>
            <Errored fallback={PeerFailure}>
                <Loading
                    fallback={
                        <p role="status">Loading sibling…</p>
                    }
                >
                    <Peer input={peer} />
                </Loading>
            </Errored>
            <button onClick={() => inner = -13}>Fail inner</button>
            <button onClick={() => inner = 13}>Restore inner</button>
            <button onClick={() => outer = -3}>Fail outer</button>
            <button onClick={() => outer = 3}>Restore outer</button>
            <button onClick={() => peer = -23}>Fail sibling</button>
            <button onClick={() => peer = 23}>Restore sibling</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## Start with an inner failure

Choose Preview and **Fail inner**. Only the inner panel becomes a fallback;
the outer result and sibling stay usable. **Retry inner** repeats its failing
input, so the fallback remains. **Restore inner** repairs the input and
reveals the panel with its local counter retained.

An input change invalidates its dependent work. Changing only the outer input
does not silently retry an independent failed inner request. Explicitly
retrying a failed outer boundary retries failed or unfinished work throughout
that guarded subtree. Sibling requests and state remain independent.

## Then fail the outer scope

Choose **Fail inner**, then **Fail outer**. The outer fallback replaces the
whole guarded group, including the inner fallback. Hidden child buttons cannot
act, and saved inner retry callbacks lose their authority when the parent fails.
**Retry outer** keeps its fallback until fresh descendant work becomes ready
or produces a newly handled failure. An old retained child fallback cannot
satisfy that fresh attempt. **Restore outer** changes the parent input; an
independently failed inner panel can remain on its own fallback until repaired.

## Combine readiness and failures

Loading owns first readiness; Errored owns safe failure output. A handled
failure satisfies only its own subtree's output readiness. Reveal can release
such a slot according to sequential, together or natural order. Those policies
control visibility, while independent requests still start immediately.

Completed success and error pages resume in browser Wasm without refetching or
rewriting their initial DOM. Retry starts fresh owned tasks. Pending requests
and sockets are never copied into the state image.

## Current limits

The implementation supports up to eight static error scopes and named pure
fallbacks. It rejects Show/For on the same page and declarations, effects, async
work or arbitrary components inside error fallbacks. Fallback-thrown escalation,
rich domain errors, dynamic membership and streaming remain open. This nested
example uses local async HTTP capabilities; combined multi-error server RPC is
not validated. Existing single-error server examples remain supported.

See [Errored reference](../../reference/errored.md) and
[composing boundaries](boundary-composition.md).
This implementation takes guidance from [Solid's Errored reference](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/);
this page describes Gandr's bounded implementation, not full Solid compatibility.
