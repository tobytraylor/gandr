---
title: "Async dependencies / Gandr"
description: "Start independent work together and wait where its result is consumed."
eyebrow: "CONCEPTS"
---

# Async dependencies

Start independent work together and wait where its result is consumed.

## Independent and dependent work
When execution reaches independent async `let` bindings, the runtime dispatches them without waiting for one to finish. Each consumer waits only for the values it needs. An explicit [`await`](../../reference/async.md#let-and-await) introduces a sequencing barrier. An ordinary `if` waits for its condition before choosing a branch; unselected work is not started speculatively. See [How async requests start](async-dispatch.md) for the compiler and event-loop walkthrough.

## Loops that wait without losing their place

A bounded count or half-open range loop saves its index and continuation when
an iteration waits. Work started by that iteration settles before the frame
slots are reused for the next one. Nested loops retain separate counters and
`break`/`continue` targets. This is sequencing within the loop, not serialization
of unrelated tasks elsewhere in the program.

The [saved-loop GSX and JavaScript comparison](/learn/examples/saved-async-loops)
shows the same iteration order using explicit Promise waits in JavaScript.
An integer `var` accumulator retains its value across suspensions. Use `+=`
after an awaited result becomes available. Immutable locals retain the value
copied when their binding runs, even if the accumulator changes later.
Arbitrary iterators and general mutation remain outside this bounded profile.

An async expression can initialize a mutable integer with explicit
[`await`](../../reference/async.md#let-and-await). The declaration waits for that
result before continuing. An unawaited async-dependent expression cannot also
read a mutable cell: copy the current value into an immutable local, or explicitly
wait before using it.

<!-- gandr:example {"ref":"ExampleSavedAsyncLoopsPlayer"} -->

**`examples/async/SavedLoop.gsx`**

```gsx
// A bounded saved loop keeps its index in the generated async frame.
// Iteration-owned requests settle before their frame slots are reused.
extern async fn fetchNumber(id: i64) -> i64;

async fn loopBody(id: i64) -> i64 {
    for i in id // ".." is comment text, not a range
    {
        if i == 0 { continue; }
        if i == 20 { break; }
        let value = fetchNumber(id + i);
        // This intentionally does not await `value`: the loop must drain
        // each iteration-owned task before reusing its frame slots.
    }
    return id;
}

async fn rangeBody(id: i64) -> i64 {
    for i in -2..3 {
        let value = await fetchNumber(id + i);
    }
    return id;
}

async fn emptyRange(id: i64) -> i64 {
    for i in 5..5 { let value = fetchNumber(id + i); }
    return id;
}

async fn reverseRange(id: i64) -> i64 {
    for i in 5..2 { let value = fetchNumber(id + i); }
    return id;
}

async fn rangeUnused(id: i64) -> i64 {
    for i in -2..3 {
        let value = fetchNumber(id + i);
    }
    return id;
}

async fn App(id: i64) -> i64 { return loopBody(id); }

async fn plainCount(id: i64) -> i64 {
    for i in id {
        let value = fetchNumber(id + i);
    }
    return id;
}

async fn nestedBody(id: i64) -> i64 {
    for i in 2 {
        for j in 3 {
            if j == 0 { continue; }
            if j == 2 { break; }
            let value = fetchNumber(id + i * 10 + j);
        }
    }
    return id;
}

async fn accumulate(id: i64) -> i64 {
    var total = 0;
    for i in id {
        let value = await fetchNumber(id + i);
        total += value;
    }
    return total;
}

async fn accumulatorSnapshot(id: i64) -> i64 {
    var total = 0;
    let saved = total;
    var other = 1;
    let value = await fetchNumber(id);
    total += value;
    other += value;
    return saved + total + other;
}

async fn returnFromLoop(id: i64) -> i64 {
    for i in 3 {
        let value = await fetchNumber(id + i);
        if i == 1 { return value; }
    }
    return id;
}

async fn returnWithUnusedWork(id: i64) -> i64 {
    for i in 3 {
        let value = fetchNumber(id + i);
        if i == 1 { return id; }
    }
    return id;
}

async fn returnFromEmptyLoop(id: i64) -> i64 {
    for i in 0 { if i == 0 { return i; } }
    return id;
}

async fn unconditionalLoopReturn(id: i64) -> i64 {
    for i in 2 { return id; }
    return -1;
}

async fn nestedLoopReturn(id: i64) -> i64 {
    for i in 2 {
        for j in 2 {
            let value = await fetchNumber(id + i * 10 + j);
            if j == 1 { return value; }
        }
    }
    return -1;
}
```

**`examples/async/SavedLoop.js`**

```javascript
// JavaScript comparison for SavedLoop.gsx. The deferred fetch makes each
// suspension visible; the Goose frame keeps the same loop index across it.
export async function loopBody(id, fetchNumber) {
  for (let i = 0; i < id; i += 1) {
    if (i === 0) continue;
    if (i === 20) break;
    await fetchNumber(id + i);
  }
  return id;
}

export async function rangeBody(id, fetchNumber) {
  for (let i = -2; i < 3; i += 1) {
    await fetchNumber(id + i);
  }
  return id;
}

export async function nestedBody(id, fetchNumber) {
  for (let i = 0; i < 2; i += 1) {
    for (let j = 0; j < 3; j += 1) {
      if (j === 0) continue;
      if (j === 2) break;
      await fetchNumber(id + i * 10 + j);
    }
  }
  return id;
}

export async function plainCount(id, fetchNumber) {
  for (let i = 0; i < id; i += 1) await fetchNumber(id + i);
  return id;
}

export async function accumulate(id, fetchNumber) {
  let total = 0;
  for (let i = 0; i < id; i += 1) {
    const value = await fetchNumber(id + i);
    total += value;
  }
  return total;
}

export async function accumulatorSnapshot(id, fetchNumber) {
  let total = 0;
  const saved = total;
  let other = 1;
  const value = await fetchNumber(id);
  total += value;
  other += value;
  return saved + total + other;
}

export async function returnFromLoop(id, fetchNumber) {
  for (let i = 0; i < 3; i++) {
    const value = await fetchNumber(id + i);
    if (i === 1) return value;
  }
  return id;
}

export async function returnFromEmptyLoop(id, fetchNumber) {
  for (let i = 0; i < 0; i++) if (i === 0) return i;
  return id;
}

export async function returnWithUnusedWork(id, fetchNumber) {
  const owned = [];
  try {
    for (let i = 0; i < 3; i++) {
      const pending = fetchNumber(id + i);
      owned.push(pending);
      if (i === 1) return id;
      await pending;
    }
    return id;
  } finally {
    // JavaScript needs this explicit join to model Gandr's owned-work rule.
    await Promise.all(owned);
  }
}

export async function unconditionalLoopReturn(id) {
  for (let i = 0; i < 2; i++) return id;
  return -1;
}

export async function nestedLoopReturn(id, fetchNumber) {
  for (let i = 0; i < 2; i++) {
    for (let j = 0; j < 2; j++) {
      const value = await fetchNumber(id + i * 10 + j);
      if (j === 1) return value;
    }
  }
  return -1;
}
```
<!-- /gandr:example -->

## Replace an owned record across waits

A standalone --async function can replace a bounded declared record local
with an explicitly awaited record result. A let snapshot retains the previous
immutable handle while the var local receives the next record, including its
owned UTF-8 fields. This is whole-record replacement, not field mutation or an
escaping mutable alias.

For App(0), the first record remains Ada π 🪿, while the replacement is
Bea π 🪿 with its updated scalar fields. Disposing an invocation cancels its
pending request and rejects a later completion. Record and text handles remain
in the invocation's append-only bounded store until disposal; exhaustion is a
structured CAPACITY failure rather than reclamation or truncation. The
handwritten JavaScript comparison uses ordinary promises for equivalent
sequencing and snapshots; it is not automatically joined to the compiler
source.

<!-- gandr:example {"ref":"ExampleAsyncMutableRecordPlayer"} -->

**MutableRecord.gsx**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

struct Person { name: string, visits: i64, active: bool }

async fn loadPerson(id: i64) -> Person {
    await fetchNumber(id);
    if id > 0 { return Person { name: "Bea π 🪿", visits: 2, active: true }; }
    return Person { name: "Ada π 🪿", visits: 1, active: false };
}

async fn App(id: i64) -> string {
    var person = await loadPerson(id);
    let snapshot = person;
    person = await loadPerson(id + 1);
    print(snapshot.name);
    print(person.name);
    print(snapshot.visits);
    print(person.active);
    return person.name;
}

async fn capacityRecords(id: i64) -> i64 {
    var person = await loadPerson(id);
    for i in 40 { person = await loadPerson(id + i + 1); }
    return person.visits;
}
```

**MutableRecord.js**

```javascript
export async function app(id, fetchNumber, observe = () => {}) {
    const loadPerson = async key => {
        await fetchNumber(key);
        return key > 0
            ? {name: 'Bea π 🪿', visits: 2, active: true}
            : {name: 'Ada π 🪿', visits: 1, active: false};
    };
    let person = await loadPerson(id);
    const snapshot = person;
    person = await loadPerson(id + 1);
    observe(snapshot.name);
    observe(person.name);
    observe(snapshot.visits);
    observe(person.active);
    return person.name;
}
```

**capabilities.goose**

```goose
// Host binding policy is ordinary Goose; the compiler does not recognize fetch names.
namespace async_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

## A mutable value across two waits

The first result initializes `value`. `saved` keeps a copy, while `value` can
change after the second result arrives. The JavaScript version expresses the
same sequencing and snapshot. The ordinary Goose adapter describes requests;
the native/Wasm proof supplies their controlled results.

<!-- gandr:example {"ref":"ExampleAsyncVarInitializerPlayer"} -->

**`examples/async/VarInitializer.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    var value = await fetchNumber(id);
    let saved = value;
    let other = await fetchNumber(id + 1);
    value += other;
    return saved + value;
}
```

**`examples/async/VarInitializer.js`**

```javascript
// JavaScript comparison for VarInitializer.gsx.
export async function App(id, fetchNumber) {
  let value = await fetchNumber(id);
  const saved = value;
  const other = await fetchNumber(id + 1);
  value += other;
  return saved + value;
}
```

**`examples/async/capabilities.goose`**

```goose
// Host binding policy is ordinary Goose; the compiler does not recognize fetch names.
namespace async_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

## Async signals
An async function result can initialize a signal. The async-view profile waits for each coherent update group, retaining its previous completed values during refresh. Zero-argument initializers run once per owner, and their completed SSR values resume without refetch.

See [async signals](../../../examples/async/Signals.gsx), [zero-argument functions](../../../examples/async/ZeroArguments.gsx), [owned records](../../../examples/async_records/Component.gsx) and [flat record arguments](../../../examples/async_record_args/Component.gsx) for the real compiled inputs.

The async-view capacity proof exercises eight independent signals in one
static owner. It is a bounded widening of the existing profile, not dynamic
component ownership or an unbounded scheduler; see [wider async capacity](../../../examples/async/WideSignals.gsx).

## Selected async dependencies

A conditional async signal starts only its selected call. Its boolean condition
and selected arguments are tracked; changing an inactive input does not start a
fetch or replace the active pending job. Changing the condition retires obsolete
exclusive work before starting the other branch. Late results cannot publish.

<!-- gandr:example {"ref":"ExampleBranchDependenciesPlayer"} -->

**`App.gsx`**

```gsx
fn BranchDependencies() {
    signal useLeft = true;
    signal left = 1;
    signal right = 20;
    signal result = useLeft ? loadLeft(left): loadRight(right);

    return (
        <section>
            <h1>Selected async dependencies</h1>
            <p>Left selected: <strong>{useLeft}</strong></p>
            <p>Left input: <strong>{left}</strong></p>
            <p>Right input: <strong>{right}</strong></p>
            <p>Result: <strong>{result}</strong></p>
            <button onClick={() => useLeft = !useLeft}>Switch branch</button>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => refresh(result)}>Refresh selected</button>
        </section>
    );
}
```


**`Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10;
}

async fn loadRight(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 100;
}
```


**`Capabilities.goose`**

```goose
namespace branch_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "fetchNumber");
    var path: u8[>..] = [];
    format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```


**`page.goose.in`**

```text
// Native HTTP adapter; component values, continuations and publication are generated.
namespace branch_server;
import std;
import os;
import base64;
import branch_model;
import branch_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = branch_model; namespace view = branch_model_owner; namespace q = async_tasks;
extern fn r_now() -> i64;
extern fn r_get(id: i64, tag: i32, port: i32, path: const u8[:]) -> bool;
extern fn r_timer(id: i64, tag: i32, delay: i64) -> bool;
extern fn r_cancel(id: i64, tag: i32) -> bool;
extern fn r_reply_type(id: i64, status: i32, mime: i32, body: const u8[:]) -> bool;
struct Binding { tag: i32 = 0, ticket: q::Token = q::Token {} }
struct Frame { id: i64 = 0, port: i32 = 0, state: view::Owner = view::empty(), next: i32 = 1, continuation_tag: i32 = 0, next_continuation_tag: i32 = -2, failed: bool = false, bindings: Binding[128] = [Binding {}; 128] }
var frames: Frame[16]; var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/branch-dependencies.wasm", wasm)); }
fn drain(f: Frame&) {
    var admission_failed = false;
    loop {
        let work, ok = view::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE {
            if f.continuation_tag != 0 && !view::has_continuations(f.state) { r_cancel(f.id, f.continuation_tag); f.continuation_tag = 0; }
            for i in 128 { if f.bindings[i].tag != 0 && f.bindings[i].ticket.owner == work.ticket.owner { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CANCEL {
            for i in 128 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, work.ticket) { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CONTINUE {
            if f.continuation_tag != 0 { continue; }
            let tag = f.next_continuation_tag; if tag >= -1 || tag <= -2147483647 || !r_timer(f.id, tag, 0) { view::dispose(f.state); f.continuation_tag=0; f.failed=true; admission_failed=true; continue; } f.next_continuation_tag -= 1; f.continuation_tag=tag;
        } else {
            let tag = f.next; f.next++;
            if work.request.operation != 1 || tag <= 0 || tag >= 0x7fffffff || f.bindings[tag % 128].tag != 0 {
                view::complete(f.state, work.ticket, 503, ""); continue;
            }
            f.bindings[tag % 128] = Binding { tag: tag, ticket: work.ticket };
            if !r_get(f.id, tag, f.port, work.request.bytes[..work.request.size]) {
                f.bindings[tag % 128] = Binding {}; view::complete(f.state, work.ticket, 503, "");
            }
        }
    }
    if admission_failed { r_cancel(f.id, -1); r_reply_type(f.id, 503, 0, "async continuation admission failed"); }
}
fn publish(f: Frame&) {
    drain(f); if f.failed { return; } r_cancel(f.id, -1);
    if f.state.status == q::PENDING {
        let due = view::deadline(f.state);
        if due >= 0 && !r_timer(f.id, -1, max(0, due - r_now())) { view::dispose(f.state); drain(f); r_reply_type(f.id, 503, 0, "async signal deadline admission failed"); }
        return;
    }
    if f.state.status != q::SUCCEEDED || !f.state.has_view {
        r_reply_type(f.id, if f.state.status == q::TIMED_OUT { 504 } else { 502 }, 0, "initial async signal data failed"); return;
    }
    var out: u8[>..] = [];
    out.append("""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Selected async dependencies</title><link rel="stylesheet" href="/customer.css"></head><body><main><header><span id="solid-boot">Server rendered</span></header><div id="solid-view">""");
    model::html(out, f.state.published);
    out.append("""</div><p>Diagnostic host state (outside the held view):</p><pre id="solid-task-status"></pre><button id="solid-dispose">Dispose component</button><p>Only the selected branch starts work. Inactive inputs do not restart it; a branch switch cancels obsolete work. This bounded proof has one static owner and one async signal.</p></main><script id="solid-state" type="application/octet-stream" data-wasm="/branch-dependencies.wasm">""");
    let image: model::State[1] = [f.state.published]; base64::encode(out, image.to_bytes());
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>"); r_reply_type(f.id, 200, 1, out);
}
fn handle(id: i64, port: i32, path: const u8[:]) -> bool {
    if path == "/branch-dependencies.wasm" { r_reply_type(id, 200, 3, wasm); return true; }
    if path != "/branch-dependencies" { return false; }
    let slot = id % 16; if frames[slot].id != 0 { r_reply_type(id, 503, 0, "async signal admission full"); return true; }
    frames[slot] = Frame { id: id, port: port, state: view::begin(r_now()) }; publish(frames[slot]); return true;
}
fn complete(id: i64, tag: i32, status: i32, body: const u8[:]) -> bool {
    let slot = id % 16; if frames[slot].id != id { return false; }
    if tag < -1 { if frames[slot].continuation_tag != tag { return false; } frames[slot].continuation_tag=0; view::advance(frames[slot].state,r_now()); view::continue_pending(frames[slot].state); publish(frames[slot]); return true; }
    view::advance(frames[slot].state, r_now());
    if tag > 0 {
        let binding = frames[slot].bindings[tag % 128];
        if binding.tag == tag { frames[slot].bindings[tag % 128] = Binding {}; view::complete(frames[slot].state, binding.ticket, status, body); }
    }
    publish(frames[slot]); return true;
}
fn closed(id: i64) {
    let slot = id % 16; if frames[slot].id != id { return; }
    view::dispose(frames[slot].state); drain(frames[slot]); frames[slot] = Frame {};
}
```


**`build.py`**

```python
#!/usr/bin/env python3
"""Build the bounded selected-branch async example; no Node required."""
from pathlib import Path
import subprocess,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
before,plan=capture(ROOT,'branch-dependencies')
OUT=ROOT/'build/branch-dependencies';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/branch_dependencies/App.gsx','--root','BranchDependencies','--async-view','--async-timeout-ms','5000','--functions','examples/branch_dependencies/Functions.gsx','--support','examples/branch_dependencies/Capabilities.goose','--support-namespace','branch_support','--namespace','branch_model','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'branch_server.goose').write_bytes((ROOT/'examples/branch_dependencies/page.goose.in').read_bytes())
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/branch-dependencies.wasm')],cwd=ROOT,check=True)
finish(ROOT,'branch-dependencies',before,plan)
```
<!-- /gandr:example -->

This profile supports independent conditional async signals in one static component.
Selector and argument expressions read synchronous source signals or constants;
both branches call defined async functions with the same result type. Completed
SSR resumes without refetch. There is no implicit branch cache: selecting a branch
again starts fresh work. Independent async signals declared separately still
start independently; ignoring their results is not an instruction to cancel them.
Nested ownership/boundaries, async or memo inputs to the selector/calls and a
general dynamic dependency graph are outside this profile.

## Independent selected requests

Each async signal keeps its own selected dependencies. For example, price and
stock can start together while choosing different data sources. If the price
selection changes before either request finishes, only the old price request
is cancelled. The original stock request keeps running; its result is still
usable when it arrives.

The component keeps its previous complete view during the update. The retained
stock result and new price result publish together when both are ready. Changes
to inactive arguments do not fetch. Changing both selectors in one flush also
keeps this coherent publication rule.

<!-- gandr:example {"ref":"ExampleIndependentBranchesPlayer"} -->

**`Independent.gsx`**

```gsx
fn IndependentBranches() {
    signal useLeft = true;
    signal left = 1;
    signal right = 20;
    signal usePrimaryStock = true;
    signal primaryStockId = 7;
    signal backupStockId = 70;
    signal price = useLeft ? loadLeft(left): loadRight(right);
    signal stock = usePrimaryStock ? loadPrimaryStock(primaryStockId): loadBackupStock(
        backupStockId
    );

    return (
        <section>
            <h1>Independent selected async dependencies</h1>
            <p>Price branch: <strong>{useLeft}</strong></p>
            <p>Price: <strong>{price}</strong></p>
            <p>Stock branch: <strong>{usePrimaryStock}</strong></p>
            <p>Stock: <strong>{stock}</strong></p>
            <button onClick={() => useLeft = !useLeft}>Switch price</button>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button
                onClick={() => usePrimaryStock = !usePrimaryStock}
            >Switch stock</button>
            <button
                onClick={() => primaryStockId++}
            >Change primary stock</button>
            <button onClick={() => backupStockId++}>Change backup stock</button>
        </section>
    );
}
```

**`IndependentFunctions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10;
}

async fn loadRight(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 100;
}

async fn loadPrimaryStock(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 1000;
}

async fn loadBackupStock(id: i64) -> i64 {
    let value = fetchNumber(id);
    return value * 10000;
}
```
<!-- /gandr:example -->

The example uses two selected async signals; the static profile's eight-signal
limit still applies. Selectors and arguments read synchronous sources or
constants. Nested async selectors, UI boundaries and dynamic ownership are
outside this profile.

## Static async component composition

Multiple static component instances can contain async signals with separate
static lifetimes. A child can follow a live parent input while an independent sibling
retains its own completed value. Eligible sibling requests overlap, completed
SSR resumes without refetch, and publication remains coherent. The
[static composition example](../../../examples/async/StaticComponents.gsx) is the actual source.
[Independent child progress](async-dispatch.md) lets disjoint updates
finish separately while one shared change remains coherent. Dynamic mounting
and general nested UI boundaries are outside this profile. The first [Loading boundary](loading.md) now provides static first-readiness fallback and retained refresh; the bounded [Errored boundary](errored.md) provides typed local failure recovery.

## Explicit refresh and retry

Use `refresh(value)` in an event to retry an async signal with unchanged inputs,
including a zero-argument initializer. The intent stages with ordinary source
writes and is consumed at publication. The owner retires obsolete dependent
work, preserves unrelated results, and holds its previous coherent view until
replacement values are ready. A failed refresh can be retried without changing
its input. See the [refresh and retry example](../../../examples/async/Refresh.gsx).

This bounded action is fire-and-forget: it does not return a settled promise,
and [`await refresh(...)`](../../reference/async.md#async-signal-refresh) is not supported. The separate [Loading profile](loading.md) adds first-readiness fallback, while [Errored](errored.md) adds the first named typed-fallback and scoped-reset slice. Reveal, visible pending indicators and a general retry boundary API remain open.

## Event streams and delay

The separate Goose event-stream library supplies interval, debounce, delay,
sampling, latest-value joins and bounded zip. Delay retains each occurrence in
FIFO order, including repeated equal values; debounce retains the latest input
within its interval. The [stream example](../../../packages/runtime/streams/demo.goose) shows both paths
using the actual runtime source and browser clock capability.

This is explicit owned library composition, with bounded queues and cancellation.
It is not general Stream<T>, async iterable syntax or automatic GSX stream
lowering. See [async reference](../../reference/async.md) for the delay signature.

## Cancellation and stale results
Calls use generated Goose continuation frames over bounded tasks. Failure,
cancellation or a deadline retires work that is no longer relevant, and
generation checks prevent a late result from replacing a newer value. The same
rules apply on native and Wasm targets; the ownership details are an
implementation contract, not a prerequisite for using the API.

## Fixed arguments

An async signal can start with fixed inputs. It remains a read-only async value,
not a writable source just because its arguments have no reactive dependencies.
Changing `count` below does not fetch settings again. The explicit
[`refresh`](../../reference/async.md#async-signal-refresh) call repeats the request
with the same arguments and retains the prior ready value until it completes.

<!-- gandr:example {"ref":"ExampleAsyncConstantsPlayer"} -->

**`Component.gsx`**

```gsx
fn App() {
    signal count = 0;
    signal settings = loadSettings(7, true);
    return (
        <section>
            <p>Settings: {settings}</p>
            <p>Count: {count}</p>
            <button onClick={() => count++}>Increment</button>
            <button onClick={() => refresh(settings)}>Reload settings</button>
        </section>
    );
}
```

**`Functions.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn loadSettings(id: i64, enabled: bool) -> i64 {
    let value = fetchNumber(id);
    return enabled ? value: 0;
}
```

**`capabilities.goose`**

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

The extern declaration names a host capability; the small Goose adapter selects
the existing numeric teaching endpoint. The preview begins with a real native
snapshot generated at build time, so opening it does not refetch. Only the Reload
settings button makes another request. This preview is not a fresh server query
on every page request.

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

## Explicit limits
Defined functions use signature-sized argument storage under the existing frame and payload bounds; four arguments is not a current authoring limit. Integer, boolean, bounded UTF-8 string and supported record signatures retain their separate [async type contracts](../../reference/async.md). The [many-argument source](/learn/examples/async-many-arguments) exercises eight arguments. External capability adapters still take and return one integer. Multiple static components have compiler-assigned lifetimes and coherent update groups; the original composition slice remains four signals, while the current async-view capacity proof reaches eight. See the [static composition example](../../../examples/async/StaticComponents.gsx) and [wider capacity example](../../../examples/async/WideSignals.gsx). [Loading](../../reference/loading.md), [Errored](../../reference/errored.md) and [Reveal](../../reference/reveal.md) have bounded boundary contracts rather than being implied by every async example. Returned refresh promises, general async iteration and nested dynamic owners remain outside these profiles.

## Preview ready results during a refresh

Ordinary reads keep using the last coherent view during an async refresh.
An event can explicitly use [`latest(...)`](../../reference/latest.md) to
inspect a new result that is already ready, falling back to the last published
value for a sibling that is still pending. The event does not start more work
or publish the view early. See the [GSX and JavaScript comparison](/learn/examples/async-latest).

## Nested result records

A local async function can return a declared record containing another declared
record. The result owns its bounded UTF-8 fields across suspension. A component
can read the nested fields and resume its completed native state in browser
Wasm without repeating the initial request.

The following component changes its request input when Next is clicked. The
shared function constructs the nested result after its lookup completes; the
ordinary Goose capability adapter supplies that lookup.

<!-- gandr:example {"ref":"ExampleNestedAsyncRecordsPlayer"} -->

**`examples/async_records/NestedViewComponent.gsx`**

```gsx
fn App() {
    signal input = 2;
    signal value: NestedOuter = loadNested(input);
    return
    <section>
        <p>{value.inner.label}</p>
        <p>{value.inner.count}</p>
        <p>{value.active}</p>
        <button onClick={() => input++}>Next</button>
    </section>
    ;
}
```

**`examples/async_records/NestedViewFunctions.gsx`**

```gsx
struct NestedInner { count: i64, label: string }
struct NestedOuter { inner: NestedInner, active: bool }
extern async fn lookupValue(id: i64) -> i64;
async fn getNested(id: i64) -> NestedOuter {
    let value = lookupValue(id);
    return NestedOuter {
        inner: NestedInner { count: value, label: "view 🪿" },
        active: value > 0
    };
}
async fn loadNested(id: i64) -> NestedOuter { return getNested(id); }
```

**`examples/async_records/NestedViewSupport.goose`**

```goose
namespace nested_view_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    assert(name == "lookupValue");
    return async_tasks::request(1, "/nested/view", argument);
}
```

<!-- /gandr:example -->

Compile with `--async-view --functions examples/async_records/NestedViewFunctions.gsx`
and `--support examples/async_records/NestedViewSupport.goose --support-namespace nested_view_support`.
The supported shape has at most two record levels and eight scalar leaves:
integers, booleans or owned strings. Nested records in server/action wire codecs,
collection results and general nested parameters remain separate work. This
example is code-only on the website; its native-image resumption and refresh
are executed by the focused Wasm proof.

## Keep mutable local values across waits

Use an integer or boolean `var` when an async function needs to replace a local
value. An immutable `let` still captures its current value: in `App`, `snapshot`
keeps the first result after `value` receives the second. These locals belong
to the function invocation; they are not reactive signals.

An async RHS of `=` requires explicit [`await`](../../reference/async.md).
The existing integer `+=` operation waits for its RHS as a sequencing consumer.
Independent async `let` declarations still start eagerly. Bounded text replacement
is supported as shown below; escaping mutable captures remain unsupported.

In `loopReplace`, `current` starts at zero on each iteration while `total`
retains the preceding iteration's sum. `boolReplace` also distinguishes a
completed false result from pending work. The source group includes an
equivalent JavaScript version; controlled native and Wasm tests supply the
external responses, so this example is Code-only.

<!-- gandr:example {"ref":"ExampleAsyncMutableAssignmentPlayer"} -->

**`examples/async/MutableAssignment.gsx`**

```gsx
// Ordinary `=` replacement is bounded to mutable i64/bool cells.
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    var value = 0;
    value = await fetchNumber(id);
    let snapshot = value;
    var ready = false;
    ready = true;
    let next = await fetchNumber(id + 1);
    value = next;
    if ready { return snapshot + value; }
    return 0;
}

async fn loopReplace(id: i64) -> i64 {
    var total = 0;
    for i in 2 {
        var current = 0;
        current = await fetchNumber(id + i + current);
        total = await fetchNumber(id + i + 10) + total;
    }
    return total;
}

async fn boolValue(id: i64) -> bool {
    let value = await fetchNumber(id);
    return value != 0;
}

async fn boolReplace(id: i64) -> i64 {
    var ready = true;
    ready = await boolValue(id);
    if ready { return 1; }
    return 0;
}

async fn plusEquals(id: i64) -> i64 {
    var total = 0;
    total += fetchNumber(id);
    return total;
}
```

**`examples/async/MutableAssignment.js`**

```js
export async function app(id, fetchNumber) {
  let value = 0;
  value = await fetchNumber(id);
  const snapshot = value;
  let ready = false;
  ready = true;
  const next = await fetchNumber(id + 1);
  value = next;
  return ready ? snapshot + value : 0;
}

export async function loopReplace(id, fetchNumber) {
  let total = 0;
  for (let i = 0; i < 2; i++) {
    let current = 0;
    current = await fetchNumber(id + i + current);
    total = await fetchNumber(id + i + 10) + total;
  }
  return total;
}

export async function boolReplace(id, fetchNumber) {
  let ready = true;
  ready = (await fetchNumber(id)) !== 0;
  return ready ? 1 : 0;
}

export async function plusEquals(id, fetchNumber) {
  let total = 0;
  total += await fetchNumber(id);
  return total;
}
```

**`examples/async/capabilities.goose`**

```goose
// Host binding policy is ordinary Goose; the compiler does not recognize fetch names.
namespace async_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```
<!-- /gandr:example -->

## Replace owned text across waits

A mutable text local can receive an explicitly awaited bounded string. Copying
it into an immutable `let` retains that value even after a later replacement.
For `App(0)`, the snapshot prints `古い値` and the replacement prints `新しい値`.
The JavaScript counterpart uses explicit promises for the same two requests.

Each string belongs to the invocation's bounded payload store. Replacement does
not reclaim an earlier payload while that program is alive; repeated allocation
can produce a structured `CAPACITY` failure. Disposing an invocation cancels its
pending work and rejects a later completion from that invocation.

<!-- gandr:example {"ref":"ExampleAsyncMutableTextPlayer"} -->

**`MutableText.gsx`**

```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn childName(id: i64) -> string {
    await fetchNumber(id);
    if id > 0 { return "新しい値"; }
    return "古い値";
}

async fn App(id: i64) -> string {
    var title = "最初の値";
    title = await childName(id);
    let snapshot = title;
    title = await childName(id + 1);
    print(snapshot);
    print(title);
    return title;
}

async fn capacityText(id: i64) -> string {
    var text = "";
    for i in 70 { text = "0123456789"; }
    return text;
}
```

**`MutableText.js`**

```javascript
export async function app(id, fetchNumber, observe = () => {}) {
    const childName = async key => {
        await fetchNumber(key);
        return key > 0 ? '新しい値' : '古い値';
    };
    let title = '最初の値';
    title = await childName(id);
    const snapshot = title;
    title = await childName(id + 1);
    observe(snapshot);
    observe(title);
    return title;
}
```

**`capabilities.goose`**

```goose
// Host binding policy is ordinary Goose; the compiler does not recognize fetch names.
namespace async_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```

<!-- /gandr:example -->

## Explicit local contracts and branch chains

The [typed local source](/learn/examples/async-typed-locals) constrains existing
scalar, text, enum and record values without inserting an await or conversion.
The [else-if source](/learn/examples/async-else-if) selects one branch and retains
its result across a wait; requests in other branches are not started. Both are
specialized standalone async source bundles, not default-profile starter apps.
