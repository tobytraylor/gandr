---
title: "Gandr by Example / Learn"
description: "A source-first tour from a Goose program to a Gandr application."
eyebrow: "LEARN / BY EXAMPLE"
---

# Gandr by Example

This is a short, source-first tour. Each displayed program comes from the file actually compiled by the project.
Source annotations keep these readable fences synchronized with that file. The [Goose by example tutorial](https://aardappel.github.io/goose/docs/tutorial.html)
is the source of the introductory Goose teaching pattern. We adapted its
examples and credit the Goose project; Gandr-specific behavior is described
separately below.

Gandr is built on [Goose](https://aardappel.github.io/goose/). Read the
upstream [Why Goose](https://aardappel.github.io/goose/index.html#why-goose)
and [Features](https://aardappel.github.io/goose/index.html#features) pages for
the language foundation; this guide explains what Gandr adds.

## 1. Start with an ordinary Goose program

Before GSX, learn the language that the compiler emits. The checked examples
for values, inline strings, references, records, blocks and results are listed
in [Goose foundations](goose.md). The first example is source-linked and
checked during the site build:

<!-- gandr:example {"ref":"DocGooseBasics"} -->

```goose
import std;

fn twice(value: i64) -> i64 { value * 2 }

fn main() {
    let answer = twice(21);
    var count = 0;
    count += 1;
    print("answer=", answer, " count=", count);
}
```

<!-- /gandr:example -->

The same program produces:

<!-- gandr:example {"ref":"DocGooseBasicsOutput"} -->
```text
answer=42 count=1
```
<!-- /gandr:example -->

Its authored source lives in
[`GooseBasics.goose`](../../website/snippets/GooseBasics.goose) and its expected terminal output
is verified during the site build. This is Goose behavior, not a Gandr runtime
feature.

## 2. Render a component

The smallest Gandr component is a function that returns a GSX tree. The
source-linked Counter below is the same file used by the signal reference and
landing-page player:

<!-- gandr:example {"ref":"ExampleIntroCounterPlayer"} -->

```gsx
fn Counter() {
    signal count = 0;
    signal doubled = count * 2;
    return (
        <div>
            <div>
                <span>{count}</span>
                <span>× 2 =
                    <strong>{doubled}</strong>
                </span>
            </div>
            <button
                onClick={() => count++}
            >+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```

<!-- /gandr:example -->

Compare the [first component](first-component.md) with the real
[`Minimal.gsx`](../../examples/reactivity/Minimal.gsx) source. A component can
be rendered on the native server and resumed by the generated browser Wasm;
the current starter keeps this profile deliberately small.

## 3. Make state reactive

Open the [Counter source](../../examples/reactivity/Counter.gsx). It declares a
[`signal`](../reference/signal.md), reads it directly in GSX, and changes it from an event. The compiler
tracks the derived value and the runtime publishes staged writes at the event
boundary. The [reactivity guide](concepts/reactivity.md) explains committed
versus queued reads and the supported limits.

## 4. Compose functions and props

Use [components and GSX](concepts/components.md), then inspect the checked
[reactive-props example](../../examples/reactivity/examples/ReactiveProps.gsx)
and [callback example](../../examples/reactivity/examples/Callbacks.gsx).
Props are ordinary typed inputs; owner callbacks make the direction of a write
explicit. The bounded keyed collection example is the next step for retained
rows and identity.

## 5. Start asynchronous work

Read [How async requests start](concepts/async-dispatch.md), then open the
actual [Signals source](../../examples/async/Signals.gsx) and
[Refresh source](../../examples/async/Refresh.gsx). Independent eligible
requests are dispatched before the renderer needs their values. A completed
result is accepted only for the current owner generation, so an older response
cannot replace a newer refresh. The async profile has explicit limits; it is
not a general Promise or dynamic-owner implementation.

The complete checked async function source below starts the independent work
for `pair` and `extra` before waiting for their results. Inside `loadPair`,
`first` and `second` also start together. The calls to `twice` and the final
addition consume completed values.

<!-- gandr:example {"ref":"ExampleAsyncFunctionsPlayer"} -->
```gsx
// Scalar async functions shared by standalone and component examples.
extern async fn fetchNumber(id: i64) -> i64;

fn twice(value: i64) -> i64 {
    return value * 2;
}

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return twice(first + second);
}

async fn App(id: i64) -> i64 {
    let pair = loadPair(id);
    let extra = fetchNumber(id + 2);
    return pair + extra;
}
```
<!-- /gandr:example -->

This is the separate async compilation profile. Its preview uses a deterministic
capability adapter; it is not a network-fetch API you can paste into the minimal
starter. The linked guide explains the native/Wasm checks and generated frames.

## 6. Add a server boundary

The [server-functions guide](building/server-functions.md) and its
[source example](../../examples/server_functions/Server.gsx) show the native
function and browser reference as two generated sides of one declaration.
Read the [server-functions reference](../reference/server-boundaries.md) for
the supported codecs and transport checks. This is a bounded local profile,
not a database or production authentication system.

## 7. Build a complete app

The [ToDo guide](building/todo.md) is the complete sample. It links to the
actual project files, build configuration and running preview. Start with the
browser-persistent version; a persistent backend is a later release goal.

## What to read next

Follow the [learning path](learning-path.md) for the full order, or use the
[Reference](../reference/(reference).md) for exact syntax and profile limits.
The [roadmap](../../website/routes/roadmap.gsx) records features that are planned or
still being evaluated; this page does not turn those proposals into APIs.
