---
title: "Async dependencies / Gandr"
description: "Start independent work together and wait where its result is consumed."
eyebrow: "CONCEPTS"
---

# Async dependencies

Start independent work together and wait where its result is consumed.

## Independent and dependent work
When execution reaches independent async `let` bindings, the runtime dispatches them without waiting for one to finish. Each consumer waits only for the values it needs. An explicit [`await`](../../reference/async.md#let-and-await) introduces a sequencing barrier. An ordinary `if` waits for its condition before choosing a branch; unselected work is not started speculatively. See [How async requests start](async-dispatch.md) for the compiler and event-loop walkthrough.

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
struct Frame { id: i64 = 0, port: i32 = 0, state: view::Owner = view::empty(), next: i32 = 1, bindings: Binding[128] = [Binding {}; 128] }
var frames: Frame[16]; var wasm: u8[>..] = [];
fn load_assets() { assert(read_file("build/public/branch-dependencies.wasm", wasm)); }
fn drain(f: Frame&) {
    loop {
        let work, ok = view::take_work(f.state); if !ok { break; }
        if work.kind == q::CANCEL_SCOPE {
            for i in 128 { if f.bindings[i].tag != 0 && f.bindings[i].ticket.owner == work.ticket.owner { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
        } else if work.kind == q::CANCEL {
            for i in 128 { if f.bindings[i].tag != 0 && q::same(f.bindings[i].ticket, work.ticket) { r_cancel(f.id, f.bindings[i].tag); f.bindings[i] = Binding {}; } }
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
}
fn publish(f: Frame&) {
    drain(f); r_cancel(f.id, -1);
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
    let image: model::State[1] = [f.state.published]; base64::encode(out, bytes_of(image));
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
Defined functions accept zero to four integer, boolean or bounded UTF-8 string arguments and scalar, bounded string or flat-record results. External capability adapters still take and return one integer. Multiple static components have compiler-assigned lifetimes and coherent update groups; the original composition slice remains four signals, while the current async-view capacity proof reaches eight. See the [static composition example](../../../examples/async/StaticComponents.gsx) and [wider capacity example](../../../examples/async/WideSignals.gsx). The separate first [Loading slice](../../reference/loading.md) and bounded [Errored slice](../../reference/errored.md) are implemented. Reveal, returned refresh promises, general async iteration and nested dynamic owners are outside this profile.
