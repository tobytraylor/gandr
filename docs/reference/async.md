---
title: "async / await / Gandr"
description: "Dependency-driven calls with explicit sequencing barriers."
eyebrow: "LANGUAGE REFERENCE"
---

# async / await

Dependency-driven calls with explicit sequencing barriers.

## Functions and values
Defined async functions accept zero to four integer, boolean or bounded UTF-8 string arguments and return an eventual integer, boolean, bounded UTF-8 string or flat shared record. Pure helpers accept supported scalar/bounded-text parameters and return one scalar expression. External capability adapters remain one integer to one integer. Local flat-record argument forwarding is shown separately; it is not a general transport codec.

## Backend capability declarations

An `async fn` has a body that Gandr lowers into resumable task steps. It does not
automatically run on the server: shared async code has native and browser
implementations. A `server async fn` explicitly keeps its body on the server;
browser calls use a generated typed endpoint.

An `extern async fn` has no GSX body. It declares an operation supplied by the
capability adapter, which creates a task request and receives completion from
the host. For example, the private `lookupNumber` declaration in the
[server input](../../examples/server_functions/Server.gsx) is implemented through
the native request adapter in `capabilities.goose`.
It is not itself a public server endpoint.

The `async` modifier allows work to suspend; it does not promise a new thread.
The host capability determines whether the operation uses nonblocking I/O or
native worker execution.

The synchronous `extern fn` form in an action server input calls an immediate
native implementation instead. Use the [server action declaration guide](actions.md#choose-the-declaration)
to distinguish explicit writes from rerunnable server reads and private capabilities.

## Fixed async inputs

An async signal may call a defined function with literal or stable arguments:
[`signal settings = loadSettings(7, true)`](signal.md). It starts when the owner starts, then
retains its ready value across unrelated source changes. It is read-only. An
explicit [`refresh`](async.md#async-signal-refresh) repeats the same inputs;
unchanged flushes and completed-state resumption do not start another request.
See the [fixed-argument example](../learn/concepts/async.md#fixed-arguments).

## Text arguments

A defined async function can accept a text signal and retain its value across suspension. The caller stages replacement inputs and keeps the previous coherent view until the replacement completes. This does not change the integer-only external adapter ABI.

<!-- gandr:example {"ref":"ExampleAsyncStringArgsPlayer"} -->

**`Component.gsx`**

```gsx
fn App() {
    signal query = "Ada";
    signal reply = confirm(query);
    return (
        <main>
            <p>Query: {query}</p>
            <p>Reply: {reply}</p>
            <button onClick={() => query = "Grace"}>Use Grace</button>
            <button onClick={() => query = "Ada"}>Use Ada</button>
        </main>
    );
}
```


**`Functions.gsx`**

```gsx
// Bounded string arguments reuse the existing async value payload arena.
extern async fn fetchNumber(id: i64) -> i64;

async fn confirm(query: string) -> string {
    let length = query.len;
    let first = fetchNumber(length);
    let second = fetchNumber(length + 1);
    if length > 0 {
        let total = first + second;
        return query;
    }
    let total = first + second;
    return query;
}
```


**`capabilities.goose`**

```goose
namespace async_string_args_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = [];
    format(path, "/async-string-args/input/", argument);
    return async_tasks::request(1, path, argument);
}
```
<!-- /gandr:example -->

## Bounded capacity and record arguments

The current static async-view profile accepts up to eight independent async
signals in one owner, subject to the existing 63-field state limit. The
[capacity example](../../examples/async/WideSignals.gsx) is source-backed and
code-only. A separate [record-argument example](../../examples/async_record_args/Component.gsx)
passes one bounded flat record through local async functions; it does not add
general nested records, collections or rich transport codecs.

## let and await
Independent reached let initializers may start concurrently. Required arguments and ordinary consumers wait for readiness. An explicit await sequences later statements. Normal function completion joins owned work, including unconsumed initializers, so a ready return cannot hide an owned failure.

## Control flow and ownership
Ordinary if waits for its condition before selecting a branch; logical and conditional expressions preserve short-circuit behavior. Failure, deadline and cancellation stop exclusively owned work, with generation checks against stale results.

## Async signal refresh

`refresh(asyncSignal)` is supported in events in the bounded async-view profile.
It stages retry intent with source writes, retries unchanged or zero-argument
inputs, cancels obsolete transitive work and retains unrelated completed values.
The last coherent DOM remains visible until publication. This is a void action;
returned settled promises, `await refresh(...)` and `affects(...)` are outside this profile.
The first [Loading boundary](loading.md) handles bounded first readiness and retained refresh; broader nested readiness, Errored and Reveal are outside this profile. See
[refresh and retry](../../examples/async/Refresh.gsx).

## Owned event-stream delay

The separate runtime library accepts
`delay(owner, input, milliseconds, capacity = 8)`. Capacity is 1 through 8.
It retains equal events and FIFO due times, drains completion at the scheduled
deadlines, and supports branch-local overflow failure, immediate error handling
and owner disposal. This is an ordinary Goose runtime API, not async-function
or GSX stream syntax. The [actual stream demo](../../packages/runtime/streams/demo.goose) also covers
debounce, sample and joins.

## Static call cycles

The compiler rejects direct, mutual and helper call cycles with a named path and
source location, including shared/server function inputs. Finite-frame/depth
bounds have separate diagnostics. This does not detect every dynamic wait cycle
or establish runtime deadlock freedom. Read the
[actual cycle diagnostic checks](../../tests/async_cycles.py).

## Limits and examples
Finite acyclic calls use bounded generated frames. General loops, async iteration, local typed recovery, rich parameters and nested dynamic ownership remain unsupported. The standalone diagnostic host entry still takes one integer. See [async functions](../../examples/async/Parallel.gsx) and [zero-argument functions](../../examples/async/ZeroArguments.gsx).

## Text-returning synchronous helpers

Synchronous helpers can return bounded owned UTF-8 text. A helper still receives
ready values: in `preserveName(fetchName(id))`, the async call starts first and
the helper runs when its argument is ready. Its body does not begin and later
suspend on a parameter read. A helper can also produce a derived text signal.

<!-- gandr:example {"ref":"ExampleAsyncTextHelpersPlayer"} -->

**`examples/async_helpers/Component.gsx`**

```gsx
fn App() {
    signal id = 1;
    signal name = loadName(id);
    signal label = displayName(true, name);

    return
    <section>
        <p>Name: {label}</p>
        <button onClick={() => id = 0}>Guest</button>
        <button onClick={() => id = 1}>Ada</button>
    </section>
    ;
}
```

**`examples/async_helpers/Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

fn displayName(known: bool, name: string) -> string {
    let fallback = "Guest";
    if known {
        let selected = name;
        return selected;
    } else {
        return fallback;
    }
}

fn preserveName(name: string) -> string {
    return displayName(true, name);
}

async fn fetchName(id: i64) -> string {
    let number = fetchNumber(id);
    return displayName(number > 0, "Ada");
}

async fn loadName(id: i64) -> string {
    return preserveName(fetchName(id));
}
```

**`examples/async_constants/capabilities.goose`**

```goose
namespace constant_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

The equivalent JavaScript call needs an explicit wait at that argument:

```js
function preserveName(name) { return name; }
async function loadName(id) {
  return preserveName(await fetchName(id));
}
```

A helper returns a self-contained text value.
The existing 256-byte UTF-8 bound applies. Helpers allow ordered pure local `let` bindings and `if`/`else` branches with typed returns on every path; general string operations and rich record-returning synchronous
helpers are outside this slice. The preview begins with a completed build-time
native snapshot, then changes the numeric backend input through the two buttons.
It does not perform a fresh async server render on each page request.
