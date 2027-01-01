---
title: "How async requests start / Gandr"
description: "Follow independent requests from GSX through generated Goose and the task event loop, before rendering."
eyebrow: "CONCEPTS"
---

# How async requests start

Gandr starts reached async calls as soon as their inputs are ready. In
`loadPair`, both calls can start with just `id`. The sum waits for both results.

## JavaScript and GSX, side by side

<!-- gandr:example {"ref":"AsyncComparisonPlayer"} -->
```javascript
// A sequential JavaScript version: the second request starts after the first.
export async function loadPair(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = await fetchNumber(id + 1);
  return (first + second) * 2;
}
```

```javascript
// The concurrent JavaScript version: both independent requests start together.
export async function loadPair(id, fetchNumber) {
  const [first, second] = await Promise.all([
    fetchNumber(id),
    fetchNumber(id + 1),
  ]);
  return (first + second) * 2;
}
```

```gsx
// Canonical async request pipeline for the compilation comparison.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return (first + second) * 2;
}

async fn App(id: i64) -> i64 {
    return loadPair(id);
}
```
<!-- /gandr:example -->

Use explicit [`await`](../../reference/async.md#let-and-await) when later work must wait at that point. An ordinary
blocking helper still runs synchronously.

## What can run together

- Independent calls can start in the same event-loop turn. A synchronous helper
  that needs one result waits for that value; other ready work can proceed.
- A pipeline can start its next call while an independent sibling is still
  waiting. Two arguments to one call can also start independently.
- A call that needs another result must wait for it. An `if` waits for its
  condition and starts work only in the selected branch.
- A reached async call still belongs to its scope when its result goes unused.

The [dependency examples](/learn/examples/async-dependencies) show the code and
execution order for these cases. See the [async reference](../../reference/async.md)
for supported syntax and types.

## Read the recorded trace

Open the [compiled dispatch example](/learn/examples/async-dispatch).
Its parent and three child instances each start a pair of requests. The
controlled native run records all eight starts before any completion or
HTML rendering. Open `dispatch-trace.txt` to follow the run or
`generated/async_parent_child_model_tasks.goose` to see the frames the compiler
emits. This fixture uses a known static component tree and buffered rendering.

When I/O completes, the event loop resumes the matching frame and starts any
newly ready work. Several requests can be in flight on one event-loop thread.

## Watch requests and rendering separately

<!-- gandr:example {"ref":"AsyncIllustrationPlayer","kind":"illustration"} -->
```text
Start independent work -> render ready nodes
Pending node after shared wait -> emit a slot, continue
Result arrives -> fill its slot
```
<!-- /gandr:example -->

**Stream as ready** sends static HTML early. If a region is still pending at the
shared deadline, the renderer emits a placeholder and later patches that slot.
**Wait for all** uses the same overlapping requests and sends the completed
result together.

This animation illustrates the sequence. The [streaming example](../building/streaming.md)
runs the bounded streaming profile. See [Reveal](reveal.md) for when ready
siblings become visible.
