---
title: "Gandr by Example / Learn"
description: "A source-first tour from a Goose program to a Gandr application."
eyebrow: "LEARN / BY EXAMPLE"
---

# Gandr by Example

Start with ordinary Goose values and functions, then add reactive state and a browser interface. The [Goose by example tutorial](https://aardappel.github.io/goose/docs/tutorial.html)
is the source of the introductory Goose teaching pattern. We adapted its
examples and credit the Goose project; Gandr-specific behavior is described
separately below.

Gandr is built on [Goose](https://aardappel.github.io/goose/). Read the
upstream [Why Goose](https://aardappel.github.io/goose/index.html#why-goose)
and [Features](https://aardappel.github.io/goose/index.html#features) pages for
the language foundation; this guide explains what Gandr adds.

## 1. Start with an ordinary Goose program

[Goose foundations](goose.md) contains the checked programs for values, scope,
references, records, function blocks and owned results. Read the values and
scope examples there first. The next step adds component output to that same
language; it does not introduce a second expression or type system.

## 2. Render a component

The smallest Gandr component is a function that returns a GSX tree. The
Counter below derives a doubled value from its count. Clicking +1 updates both
values; Reset returns the count to zero:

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
            <button onClick={() => count++}>+1</button>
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

## Coming from Solid or JavaScript

These comparisons live in Learn alongside the other examples. Each page shows
the actual GSX source and its running preview; there is no separate comparison
gallery to follow.

| Start with | What to compare | Solid reference |
| --- | --- | --- |
| [Shipping estimate](/learn/examples/shipping) | Derive subtotal, shipping and total from quantity instead of synchronizing several writable values. | [Reactivity](https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate) |
| [Derived cart](/learn/examples/cart) | Compute discount and total as derivations rather than writing them from effects. | [Avoid unnecessary effects](https://docs.solidjs.com/guides/avoid-unnecessary-effects/) |
| [Live component props](/learn/examples/props) | Pass reactive values through component boundaries without turning them into snapshots. | [Component props](https://docs.solidjs.com/concepts/components-and-jsx/#props) |
| [Conditional classes](/learn/examples/conditional-classes) | Change semantic CSS classes from reactive conditions. | [Class properties](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/) |

Gandr uses [`signal`](../reference/signal.md) declarations and bare reads where Solid uses signal and
memo accessors. The linked Solid examples are adapted within Gandr's supported
scope. These are language comparisons, not performance results or full compatibility
claims. Continue with [typed callbacks](/learn/examples/callbacks),
[draft updates](/learn/examples/stores) and [keyed rows](/learn/examples/keyed)
for the related Gandr examples.

## What to read next

Follow the [learning path](learning-path.md) for the full order, or use the
[Reference](../reference/(reference).md) for exact syntax and profile limits.
The [roadmap](../../website/routes/roadmap.gsx) records features that are planned or
still being evaluated; this page does not turn those proposals into APIs.
