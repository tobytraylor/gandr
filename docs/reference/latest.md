---
title: "latest / Gandr"
description: "Preview queued event state without publishing a new committed view."
eyebrow: "REACTIVITY REFERENCE"
---

# latest

Preview queued event state without publishing a new committed view.

## Purpose
In supported event expressions, latest(expression) evaluates a projection using queued source values. It does not update the committed view, the DOM or effects.

## Ordinary reads
An explicit source name on the right-hand side remains a committed read. Compound assignment targets and updater arguments use queued values. latest is the explicit way to request a queued projection rather than changing all read semantics.

## Async values
In the bounded async-view profile, `latest(...)` can read a generation-valid
ready async result while another owned result is still pending. If a result is
not ready in the current refresh, the last coherent published result is used as
the retained fallback. A pending initial view still rejects the event without
evaluating it, and stale completions cannot overwrite a newer generation.

This is an event preview only: it does not start work, publish the view, or
replace the ordinary owner refresh path. Dynamic children, arbitrary async
flush scopes and general async expression suspension remain unsupported.

The [native/Wasm proof](../../tests/async_latest.py) also executes the generated
client through the browser bridge, using the native SSR image. It covers ready
fast/retained slow previews, queued source increments, superseded requests,
disposal and a second independent static child. Retired requests are cancelled
before their job storage is reused.

## Examples
See [flush](flush.md) for publication and the [reactivity guide](../learn/concepts/reactivity.md) for the scheduling model.
The source-backed async example is
[AsyncLatest](../../examples/async_latest/Component.gsx), with a small
[JavaScript comparison](../../examples/async_latest/Comparison.js).

## Preview a partly completed refresh

The first button starts another refresh and reads the results that are ready
at that event turn. If the new fast result becomes ready before the slow result,
a later click can preview that fast value while retaining the last published
slow value. The second button also demonstrates that a queued source write
participates in a source-only derived value. These previews do not publish the
coherent async view early.

The component uses `loadPair` from the displayed shared functions file; its
capability adapter supplies the actual request. Compile it with `--async-view`,
`--functions examples/async/Parallel.gsx` and
`--support examples/async/signal-capabilities.goose`.

<!-- gandr:example {"ref":"ExampleAsyncLatestPlayer"} -->

**`examples/async_latest/Component.gsx`**

```gsx
// Async-dependent latest uses the current ready value and retains the last
// coherent sibling value while that sibling is still pending.
fn App() {
    signal id = 17;
    signal fast = loadPair(id);
    signal slow = loadPair(id + 1);
    signal seen = 0;
    signal retained = 0;
    signal doubled = id * 2;
    signal sourceSeen = 0;

    return (
        <>
            <button onClick={
                () => {
                    refresh(fast);
                    refresh(slow);
                    seen = latest(fast);
                    retained = latest(slow);
                }
            }>Refresh and preview</button>
            <button onClick={
                () => {
                    id++;
                    seen = latest(fast);
                    sourceSeen = latest(doubled);
                }
            }>Queue source and preview</button>
            <p>Fast preview: {seen}</p>
            <p>Retained sibling: {retained}</p>
            <p>Queued memo: {sourceSeen}</p>
        </>
    );
}
```

**`examples/async/Parallel.gsx`**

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

**`examples/async/signal-capabilities.goose`**

```goose
namespace async_signal_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

**`examples/async_latest/Comparison.js`**

```javascript
// Plain-JavaScript counterpart for the bounded async-latest example.
// Both requests start immediately. Until the new generation has both values,
// snapshot() uses ready values from that run and the last coherent published
// pair for the other sibling. Older completions cannot replace newer data.
const UNSET = Symbol("unset");

export function createAsyncLatest({ request }) {
  let generation = 0;
  let active = null;
  let published = null;
  let acceptedCompletions = 0;
  let staleCompletions = 0;

  function start(input) {
    const run = { generation: ++generation, fast: UNSET, slow: UNSET };
    active = run;
    for (const name of ["fast", "slow"]) {
      const pending = request(name, input);
      Promise.resolve(pending).then((value) => {
        if (active !== run) {
          staleCompletions += 1;
          return;
        }
        run[name] = value;
        acceptedCompletions += 1;
        if (run.fast !== UNSET && run.slow !== UNSET) {
          published = { fast: run.fast, slow: run.slow };
        }
      });
    }
    return run.generation;
  }

  function snapshot() {
    if (!active) throw new Error("async-latest has not started");
    if (!published && (active.fast === UNSET || active.slow === UNSET)) {
      throw new Error("async-latest has no coherent published value");
    }
    const fast = active.fast === UNSET ? published.fast : active.fast;
    const slow = active.slow === UNSET ? published.slow : active.slow;
    return {
      generation: active.generation,
      ready: active.fast !== UNSET && active.slow !== UNSET,
      fast: fast === UNSET ? null : fast,
      slow: slow === UNSET ? null : slow,
      acceptedCompletions,
      staleCompletions,
    };
  }

  return { start, snapshot };
}
```

<!-- /gandr:example -->

The JavaScript controller shows explicit readiness flags, coherent published
fallback values and generation checks. It illustrates value selection only;
cancellation, error boundaries, queued signal writes and DOM integration are
still responsibilities of a reactive runtime or application.
