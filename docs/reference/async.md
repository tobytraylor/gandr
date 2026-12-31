---
title: "async / await / Gandr"
description: "Dependency-driven calls with explicit sequencing barriers."
eyebrow: "LANGUAGE REFERENCE"
---

# async / await

Dependency-driven calls with explicit sequencing barriers.

## Functions and values
Defined async functions accept a bounded signature-sized sequence of integer, boolean, bounded UTF-8 string, or supported flat-record arguments and return an eventual integer, boolean, bounded UTF-8 string or flat shared record. The generated frame and request limits are derived from the admitted signature and bounded runtime storage; they are not a four-argument authoring rule. Pure helpers accept supported scalar/bounded-text parameters, ordered local bindings and typed conditional returns. External capability adapters remain one integer to one integer. Local flat-record argument forwarding is shown separately; it is not a general transport codec.

Mutable record locals use ordinary assignment after a `var` binding:
`person.address.score = next`. The compiler resolves each declared record field
path and performs a bounded copy-on-write replacement. A `let` snapshot keeps
the previous record unchanged. Scalar and bounded-text leaves, including
already-supported nested record paths, are accepted. Integer leaves also accept
`+=`, `-=`, `*=`, `/=` and `%=`; boolean, text and enum leaves use same-type replacement with `=`.
Collections and dynamic paths are not supported. An async right-hand side must
be explicitly awaited, and a failed allocation restores payload accounting and leaves the old handle
visible. The source-backed mutation proof covers native and Wasm execution,
immutable snapshots, nested paths and capacity failure. See the
[mutable update source](/learn/examples/async-mutable-updates),
[compound record updates](/learn/examples/async-record-compound)
and [enum leaf replacement](/learn/examples/async-mutable-enum-record).

## Local type annotations

Inference remains the default. When a local contract is useful, async functions
accept `let value: i64 = ...` and `var value: i64 = ...`; pure synchronous
helpers accept annotations on their existing `let` bindings. Types come from
the existing i64/bool/string, declared-record and nominal fieldless-enum table.
An incompatible initializer reports the local name and expected/received types
at that expression. No conversion or structural record/enum coercion is added.

Annotations constrain the resolved value type; they do not add an await or
change pending-call ownership. Mutable async initializers still require explicit
`await`. Existing reassignment, text bounds and copy-on-write rules remain.
See [the complete source](/learn/examples/async-typed-locals) and
`tests/async_typed_locals.py`, which checks that valid annotated and inferred
programs generate identical model code and execute alike in native/O2 Wasm.

## Conditional branches

Async functions and their synchronous helpers accept ordinary Goose `if`,
`else if` and `else` chains. Conditions are boolean; only the selected branch
starts its own awaited calls. Mutable locals retain their values across an
await in that branch. Chains share the existing 16-level block-nesting bound.
See [the complete source](/learn/examples/async-else-if) and
`tests/async_else_if.py` for native/O2 Wasm selection, failure and cancellation.
This does not add pattern matching or local recovery syntax.

## Count and range bound expressions

Standalone async count/range loops accept integer expressions at their bounds,
including calls, arithmetic and record-member reads. A range is half-open: it
includes the start and excludes the end. Nonpositive counts and ranges whose
start is at least the end have no body iterations.

Direct range endpoints evaluate in source order. If an endpoint is pending,
the loop waits for it; each resolved bound stays in its existing frame slot
through body suspension and is not requested again on each iteration. A write
to the original mutable limit inside the body does not alter that loop's
remaining range.
Immutable async calls started before the loop can already be pending together.
This differs from a `while` condition, which is reevaluated on every pass.

See [AsyncLoopBounds.gsx](/learn/examples/async-loop-bounds),
[the source viewer](/learn/examples/async-loop-bounds), and
the native/executed-Wasm proof (`tests/async_loop_bounds.py`).
This is bounded scalar iteration with the existing task/frame runtime; it does
not add a general iterator, recovery syntax or new continuation host adapters.

## Backend capability declarations

An `async fn` has a body that Gandr lowers into resumable task steps. It does not
automatically run on the server: shared async code has native and browser
implementations. A `server async fn` explicitly keeps its body on the server;
browser calls use a generated typed endpoint.

An `extern async fn` has no GSX body. It declares an operation supplied by the
capability adapter, which creates a task request and receives completion from
the host. For example, the private `lookupNumber` declaration in the
the `examples/server_functions/Server.gsx` server input is implemented through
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
`examples/async/WideSignals.gsx` capacity example is source-backed and
code-only. A separate `examples/async_record_args/Component.gsx` record-argument example
passes one bounded flat record through local async functions; it does not add
general nested records, collections or rich transport codecs.

## let and await
Independent reached let initializers may start concurrently. Required arguments and ordinary consumers wait for readiness. An explicit await sequences later statements. Normal function completion joins owned work, including unconsumed initializers, so a ready return cannot hide an owned failure.

## Control flow and ownership
Ordinary if waits for its condition before selecting a branch; logical and conditional expressions preserve short-circuit behavior. Failure, deadline and cancellation stop exclusively owned work, with generation checks against stale results.

## While loops and later turns

The standalone `--async` profile can suspend bounded `while` loop progress and
resume it on later continuation turns. The loop counter remains owned by the
generated frame and the count is returned only after the loop completes; this
does not add a dynamic iterator or browser UI ownership model.

<!-- gandr:example {"ref":"ExampleAsyncWhilePlayer"} -->

**`examples/async/While.gsx`**

```gsx
async fn App(id: i64) -> i64 {
    var index = 0;
    while index < id {
        index += 1;
    }
    return index;
}
```

The checked example is code-only: `--async` native/Wasm tests exercise later
turns and bounded counting. This standalone source is distinct from the
owner-adapted async-view/action/server continuation examples; it makes no
async UI component or dynamic loop claim.

<!-- /gandr:example -->

## Async-view cooperative while loops

The matched `--async-view` owner profile can carry bounded CPU `while` work
across later continuation turns while independent external requests remain
owned by the same generated view. This is a code-only source group: it does
not provide a generic consumer backend, preempt synchronous helpers, or enable
the actions/server-functions profiles.

<!-- gandr:example {"ref":"ExampleAsyncViewWhilePlayer"} -->

**`examples/async/WhileView.gsx`**

```gsx
// Async-view proof source: independent CPU continuations and external work
// publish together as one coherent view. The controls intentionally create a
// newer generation while the previous generation is still pending.
fn App() {
    signal input = 5000;
    signal left = loadLeft(input);
    signal right = loadRight(input);
    signal total = left + right;

    return (
        <section>
            <p>Input: <span>{input}</span></p>
            <p>Left: <span>{left}</span></p>
            <p>Right: <span>{right}</span></p>
            <p>Total: <span>{total}</span></p>
            <button id="next" onClick={() => input++}>Next</button>
            <button id="replace" onClick={() => input = 5000}>Replace</button>
            <button id="invalid" onClick={() => input = -1}>Invalid input</button>
        </section>
    );
}
```

**`examples/async/WhileViewFunctions.gsx`**

```gsx
// Two independent async signals deliberately spend CPU turns before their
// external request. The async-view compiler owns their continuation state;
// this source does not add a JavaScript scheduler or a host-side model.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    var index = 0;
    while index < id {
        index += 1;
    }
    let remote = fetchNumber(id);
    return index + remote;
}

async fn loadRight(id: i64) -> i64 {
    var index = 0;
    while index < id * 2 {
        index += 1;
    }
    let remote = fetchNumber(id + 1);
    return index + remote;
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

<!-- /gandr:example -->

Build the source group with the matched profile and support context:

```text
scripts/gsxc examples/async/WhileView.gsx --async-view \
  --functions examples/async/WhileViewFunctions.gsx \
  --support examples/async/signal-capabilities.goose \
  --namespace async_signal_model --out build/async-view-while
```

The example is code-only and remains bounded: synchronous helpers are not
preempted, and broader B004 async ownership is still partial. Action and
RPC/server-function owners have a separate continuation adapter source group;
that group is qualified independently and does not add general fairness or
preemption.

## Async signal refresh

`refresh(asyncSignal)` is supported in events in the bounded async-view profile.
It stages retry intent with source writes, retries unchanged or zero-argument
inputs, cancels obsolete transitive work and retains unrelated completed values.
The last coherent DOM remains visible until publication. This is a void action;
returned settled promises, `await refresh(...)` and `affects(...)` are outside this profile.
The first [Loading boundary](loading.md) handles bounded first readiness and retained refresh; broader nested readiness, Errored and Reveal are outside this profile. See
`examples/async/Refresh.gsx`.

## Owned event-stream delay

The separate runtime library accepts
`delay(owner, input, milliseconds, capacity = 8)`. Capacity is 1 through 8.
It retains equal events and FIFO due times, drains completion at the scheduled
deadlines, and supports branch-local overflow failure, immediate error handling
and owner disposal. This is an ordinary Goose runtime API, not async-function
or GSX stream syntax. The actual stream demo (`packages/runtime/streams/demo.goose`) also covers
debounce, sample and joins.

## Static call cycles

The compiler rejects direct, mutual and helper call cycles with a named path and
source location, including shared/server function inputs. Finite-frame/depth
bounds have separate diagnostics. This does not detect every dynamic wait cycle
or establish runtime deadlock freedom. Read the
`tests/async_cycles.py` contains the actual cycle diagnostic checks.

## Limits and examples
Finite acyclic calls use bounded generated frames. Counted/range loops and cooperative saved `while` loops have bounded lowering; arbitrary async iteration, local typed recovery, general collection parameters and dynamic ownership remain unsupported. The standalone diagnostic host entry still takes one integer. See `examples/async/Parallel.gsx` and `examples/async/ZeroArguments.gsx` for async and zero-argument functions.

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

## Ordinary Goose helpers

Import a portable Goose package in an async source file, then call its ordinary
functions from an `async fn`. Integer, boolean, enum, owned text and supported
flat-record signatures keep their nominal types. Owned results can be retained
across an await; the existing bounded program payload store still applies.

Standalone async records may also contain a previously declared nominal
fieldless enum. The compiler stores its ordinal in the existing checked integer
cell and validates the enum declaration at construction, assignment and result
completion. Same-shaped enums from another declaration remain incompatible.
Authored record declarations have the same bounded enum-cell support in the
private static `--async-view` profile; see the code-only
`examples/async_records/EnumFieldsView.gsx` async-view enum-fields example
and its shared functions source. This is a qualified authored-record path, not
a general async UI boundary or foreign adapter.

Foreign enum-record adapters remain admitted in standalone `--async` under the
bounded mapping contract in the [foreign-enum-records design](https://github.com/tobytraylor/gandr/blob/main/docs/design/foreign-enum-records.md).
The private static async-view extension has focused native/Wasm owner and
client-bridge qualification; actions, collections and RPC combinations remain gated. This
foreign-adapter qualification is separate from the authored async-view proof.

### Scalar enum signals in async-view

The private static `--async-view` profile also admits a scalar async function
whose result is a previously declared fieldless enum. Initial and immediate
completion paths validate the ordinal before owner publication and map it back
to the nominal member used by generated state. The code-only
`examples/async_records/ScalarEnumView.gsx` scalar enum signals example
covers awaited and immediate results. This reuses the existing integer-backed
cell and does not widen server/RPC codecs, actions, collections or foreign
enum-record adapters.

The first two files below demonstrate standalone `--async` calls. The shared
function and component files use the same helper with `--async-view`. The
capability module supplies the external request. This is a code-only example
with native/Wasm and actual bridge tests, rather than an HTTP demo route.

<!-- gandr:example {"ref":"ExampleAsyncImportsPlayer"} -->

**`examples/async_imports/Main.gsx`**

```gsx
import helpers from "./helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    let adjusted = helpers::adjust(raw);
    return adjusted;
}

async fn snapshotLabel(id: i64) -> string {
    let raw = await fetchNumber(id);
    let text = helpers::label(raw);
    let snapshot = text;
    let next = await fetchNumber(id + 1);
    return snapshot;
}

async fn loadSummary(id: i64) -> helpers::Summary {
    let raw = await fetchNumber(id);
    let saved = helpers::summarize(raw);
    let next = await fetchNumber(id + 1);
    return helpers::copySummary(saved);
}

async fn modePath(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    let mode = helpers::modeFor(raw);
    return helpers::modeScore(mode);
}

async fn isPositive(id: i64) -> bool {
    let raw = await fetchNumber(id);
    return helpers::invert(helpers::positive(raw));
}
```

**`examples/async_imports/helpers.goose`**

```goose
namespace helpers;

enum Mode { cold, warm }

struct Summary { total: i64, ok: bool, label: u8[..16] }

fn adjust(value: i64) -> i64 {
    return value * 2 + 3;
}

fn summarize(value: i64) -> Summary {
    var label: u8[..16] = [];
    format(label, "π 🪿 v", value);
    return Summary { total: adjust(value), ok: value >= 0, label: label };
}

fn copySummary(value: Summary) -> Summary {
    return value;
}

fn modeScore(mode: Mode) -> i64 {
    return if mode == Mode.warm { 1 } else { 0 };
}

fn nextMode(mode: Mode) -> Mode {
    return if mode == Mode.warm { Mode.cold } else { Mode.warm };
}

fn modeFor(value: i64) -> Mode {
    return if value >= 0 { Mode.warm } else { Mode.cold };
}

fn positive(value: i64) -> bool {
    return value >= 0;
}

fn invert(value: bool) -> bool {
    return !value;
}

fn label(value: i64) -> u8[>..] {
    var text: u8[>..] = [];
    format(text, "π 🪿 value=", value);
    return text;
}
```

**`examples/async_imports/Functions.gsx`**

```gsx
import helpers from "./helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn loadAdjusted(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    return helpers::adjust(raw);
}
```

**`examples/async_imports/AsyncView.gsx`**

```gsx
fn App() {
    signal id = 7;
    signal value = loadAdjusted(id);
    return
    <main>
        <p>{value}</p>
        <button onClick={() => id++}>Increment</button>
    </main>
    ;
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

The package namespace must match its import alias. Imported records currently
contain integer, boolean and bounded text fields. Nested nominal imported
record results are owned recursively for standalone `--async` functions and
the private static `--async-view` owner profile; nested public server-function
signatures remain rejected, as do actions and collection profiles. Local
synchronous GSX helpers may call imported helpers when every parameter and
the result is `i64`, `bool` or a nominal fieldless enum; text and record calls remain
rejected there. The source-backed scalar case is
`examples/async_imports/SyncScalar.gsx`, with native/Wasm
coverage in `tests/async_sync_imported_scalar.py`.

Defined local synchronous helpers also accept and return nominal fieldless
enums. Their bodies use ordinary typed Goose values; calls from async frames
validate the stored ordinal before converting it. Values remain owned across
awaits, and the same typed helpers can supply private async-view component
memos. Integer substitutions and distinct enum types reject. Empty enums may
remain unused declarations, but cannot appear in function signatures.
The [source group](/learn/examples/sync-enum-helpers) and
`tests/async_sync_enum_helpers.py` cover native and actual Wasm execution,
including typed owner completion; they do not provide a browser DOM proof.
Nested ordinary Goose enum calls use the same typed helper boundary. Imported
text and record calls inside local helpers still require the richer async path.

Standalone function inputs may also declare an inline enum. These types retain
nominal source checking but use the existing ordinal representation in generated
helpers. `examples/async/InlineEnumHelpers.gsx` and
`tests/async_inline_enum_helpers.py` cover two waits, mixed inline/imported
arguments and rejection of distinct enum types on native and Wasm. This proof
does not qualify inline enum values stored in component UI state.

The nested result/view sources are
`examples/async_imports/NestedResultsFunctions.gsx`
and `examples/async_imports/NestedResultsView.gsx`,
with the bridge proof in `tests/async_nested_imported_view.py`.
Server-only helper calls stay behind public server functions. The
[complete source group](/learn/examples/async-imports) includes the capability
module and the native/Wasm verification entry.


## Integer division and modulo

Defined async functions support checked i64 `/` and `%`. Division truncates
toward zero, while Goose modulo is nonnegative (`-9 % 4` is `3`). Both operands
must be ready. A literal zero divisor rejects at compile time; a dynamic zero
or MIN/-1 pair fails the owned task with INVALID before arithmetic. Lazy logical
branches stay lazy. Pure synchronous helper bodies still exclude these
operators. See [the source example](/learn/examples/async-division) and
[the precise limits](https://github.com/tobytraylor/gandr/blob/main/docs/design/async-compiler.md#checked-async-division-and-modulo).
