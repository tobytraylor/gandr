---
title: "Full-stack async UI / Gandr"
description: "Use Loading, Errored and Reveal with native/server and browser RPC calls."
eyebrow: "BUILDING APPS"
---

# Full-stack async UI

One component model, direct native server calls and generated browser RPC.

## Keep the server implementation on the server

The [complete dashboard sample](../../../examples/apps/dashboard/README.md) contains every application
file and its build configuration. Shared composition is ordinary async Goose:

<!-- gandr:example {"ref":"ExampleDashboardFile2Source"} -->
```gsx
// Shared async composition; each independent call becomes a browser RPC.
async fn loadPair(id: i64) -> i64 {
    let first = readValue(id);
    let second = readValue(id + 1);
    return (first + second) * 2;
}

async fn loadMetric(query: string) -> i64 {
    return metricByName(query);
}
```
<!-- /gandr:example -->

Its server implementation belongs in the server-only input:

<!-- gandr:example {"ref":"ExampleDashboardFile3Source"} -->
```gsx
// This entire input is native-only. Only the server declaration is public.
extern async fn backendNumber(id: i64) -> i64;
fn privateAdjustment(value: i64) -> i64 { return value + 17; }
server async fn readValue(id: i64) -> i64 {
    let value = backendNumber(id);
    return privateAdjustment(value);
}

// String inputs are owned across suspension and strictly decoded by the RPC.
server async fn metricByName(query: string) -> i64 {
    if query == "revenue" { return readValue(3); }
    if query == "orders" { return readValue(13); }
    if query == "visitors" { return readValue(23); }
    if query == "inventory" { return readValue(33); }
    return 0;
}
```
<!-- /gandr:example -->

Only `server async fn` declarations become public RPC endpoints. Helpers and
capability adapters stay native-only. Native rendering invokes that body in
process; browser code calls a generated same-origin typed POST reference. The
endpoint identity is not an authentication credential. This public sample has
no authentication or database; its backend is a deterministic HTTP data service.

## Loading keeps ready content during refresh

<!-- gandr:example {"ref":"ExampleServerLoadingPlayer"} -->

**`examples/server_boundaries/LoadingServer.gsx`**

```gsx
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
            <h1>Loading server functions</h1>
            <p>Independent server calls start together. Refresh retains the last coherent result.</p>
            <section>
                <Loading
                    fallback={
                        <p role="status">Guarded panel pending…</p>
                    }
                >
                    <Panel input={input} />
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

Independent reads start concurrently. Each Loading waits only for its own
nearest readiness scope. Once a panel is ready, refreshing it keeps the old
coherent result and local state until its replacement can publish. The
[running example](../../../examples/server_boundaries/LoadingServer.gsx) starts with completed SSR and resumes
without refetching; first-pending behavior is exercised by native/Wasm tests.

## Handle failure and retry explicitly

<!-- gandr:example {"ref":"ExampleServerErroredPlayer"} -->

**`examples/server_boundaries/ErroredServer.gsx`**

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
            <h1>Server functions and Errored</h1>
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

[Fail guarded panel](../../../examples/server_boundaries/ErroredServer.gsx) selects a persistently failing
input. Its backend failure produces a coarse safe RPC error, then Errored
selects the typed fallback. Try again retries the same input and retains that
fallback. Use working input repairs the cause. A failed retry renews the reset
generation; old or duplicate reset commands cannot launch work.

Cancellation and disposal remain lifecycle events. Removed or superseded work
cannot commit a late reply, and unguarded siblings keep their own data and DOM.
Private backend diagnostics are not exposed by the RPC failure response or
safe fallback. Rich domain error transport is outside this profile.

## Coordinate visibility without sequencing requests

<!-- gandr:example {"ref":"ExampleServerRevealPlayer"} -->

**`examples/server_boundaries/RevealServer.gsx`**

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
            <h1>Reveal with server functions</h1>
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
                href="/server-reveal/error"
            >Open completed initial-error response</a>
        </main>
    );
}
```
<!-- /gandr:example -->

Reveal applies static sequential, together or natural visibility rules while
all eligible server reads run eagerly. A handled error is output for its Loading
slot. Retry retains already released output rather than replaying first-reveal
ordering. Native/Wasm tests cover each policy with the error in either slot;
the [live preview](../../../examples/server_boundaries/RevealServer.gsx) resumes completed native state.

## Pass an editable name to a server function

The dashboard's Metric lookup panel uses an owned string signal and the same
typed input/event syntax as the [text example](../../../examples/text/TextInputs.gsx). Shared
`loadMetric(query)` calls server-only `metricByName(query)`. Both appear above
from the actual built files; the complete App source is in the sample tabs.
The browser sends checked, byte-counted UTF-8 arguments. Superseded queries are
cancelled and late replies cannot replace a newer coherent result. Unknown and
empty names return no match. No handwritten fetch stub or resource wrapper is
needed. See [Text](../../reference/text.md) for bounds and framing.

## Run the complete sample

Open [Operations dashboard](../../../examples/apps/dashboard/README.md) for code tabs, a running preview
and an exact source download. Build it from a Gandr checkout with
`python3 examples/apps/dashboard/build.py`, then run
`build/apps/dashboard/dashboard 5590` and open `/apps/dashboard/` on that port.
The source tab includes the native host and backend, build configuration,
server/shared functions and ordinary CSS.

The sample is a bounded preview: one static Errored scope, completed-only
resumption, bounded scalar/text RPC arguments and controlled data. It supplies no persistence,
authentication, mutation API, production deployment, pending-task handoff or
streaming SSR. Read the [Reference](../../reference/server-boundaries.md) for the
wire and lifetime contract and [server functions](server-functions.md)
for private-code separation. These pages explain Gandr's implementation; boundary
behavior is guided by [Solid 2's migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md),
rechecked for this increment rather than adopting removed resource APIs.
