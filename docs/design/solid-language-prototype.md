# Solid-style Goose component language prototype

The separate [scalar async-function profile](async-compiler.md) now compiles one-i64-argument/result `async fn` programs through `--async`. The component profile described here still does not lower async signals/components; keep those capabilities distinct.

Implemented December 6, 2026. Toby chose Solid-style component functions and JSX as the prototype format. This is a small language/transpiler experiment, not a commitment to every syntax detail or an implementation of all Solid 2.0 features.

The governing scope and design references are in [solid-compatibility.md](solid-compatibility.md): full Solid 2.0 functionality/general API design, Leptos for Wasm-specific choices, and GSX first. The [translated example catalog](../../examples/reactivity/examples/README.md) adds runnable shipping, cart and live-prop examples.

## Run and inspect

```bash
python3 scripts/build-reactor.py
make run
```

Open **http://127.0.0.1:5575/solid**. The application source is [Counter.gsx](../../examples/reactivity/Counter.gsx). It defines one reusable counter component and an `App` that instantiates it twice with different initial props.

```goose
fn Counter(start: i64) {
    signal count = untrack(start);
    signal doubled = count * 2;

    return (
        <button onClick={() => count++}>
            Count: {count} · Doubled: {doubled}
        </button>
    );
}

fn App() {
    return (<Counter start={2} />);
}
```

This is supported prototype syntax, also saved in [Minimal.gsx](../../examples/reactivity/Minimal.gsx). It uses Goose's `fn`/`let` and typed parameters, a **`signal` declaration keyword**, event arrows and JSX. Signals and derivations are read with **bare names**, not calls. Declarations with tracked dependencies become read-only memoized derivations; constant-only or fully untracked initializers create independently writable state. Signal writes use ordinary assignments/increments inside event handlers. It is not TypeScript input and does not generate JavaScript application code.

## What is implemented

- Integer and boolean signals, including optional `: i64` / `: bool` annotations; assignment types are checked.
- Integer/boolean pure memos, including memos derived from other memos.
- Unified declarations: `signal doubled = count * 2`; `untrack(...)` excludes reads from dependency inference and explicitly seeds independent state. Scalar ordinary `let` constants/snapshots are read-only.
- Goose-style effects: `effect(count) { value => print(value); }`, with a tracked scalar, bounded-text or flat-record trigger and untracked application after view updates. The default profile additionally supports selected ordinary Goose helper calls and one explicit scalar-handle cleanup registration; broader effects remain pending.
- Compiler-inferred dependencies from bare signal/memo reads. Application authors do not assign graph IDs, dependency masks or dispatch switches.
- Static component composition with live read-only integer expression props and separate state for each instance.
- JSX-like intrinsic elements, numeric/boolean text expressions, static attributes, dynamic numeric/boolean attributes, and `onClick` handlers.
- Semantic page content/navigation: `a`, `header`, `nav`, `article`, `pre`, `code`, lists and supporting text elements, plus selected ARIA/role attributes. Links currently require literal fragment, root-relative, HTTP(S) or mailto URLs; executable/control-character schemes and dynamic href bindings are rejected. The landing/docs site's [shared components](../../website/components.gsx) and [route pages](../../website/routes/index.gsx) exercise this subset.
- Arithmetic, comparisons, boolean operators, conditional expressions, and inline conditional strings with escaped native rendering.
- Staged writes with committed reads, automatic browser microtask batching, explicit `flush()` and event-expression `latest(...)` previews.
- Equal-value suppression and selective generated binding updates.
- Generated native SSR, versioned binary resumption, and whole-app disposal.

The example has two signals and three memos per counter. It exercises increment/decrement, a changing step, chained derived values, a boolean disabled attribute, a two-assignment reset, and an equal-value no-op. Both instances come from the same component declaration.

## Compiler pipeline

```text
.gsx source
  → lexer and recursive-descent parser
  → component/expression/markup AST
  → lexical binding resolution, type/subset checks and dependency inference
  → static instance expansion and generated ordinary Goose
  → upstream Goose → C → native execution/SSR
  → goosew → browser Wasm
```

[gsxc.goose](../../packages/compiler/gsxc.goose) implements the compiler in ordinary Goose, with separate parser, lowering, emission and SHA-256 modules. It does not execute source expressions or rewrite source with regex substitutions. Parsing and lowering operate on structured AST nodes stored in growable arenas with integer handles. The [compiler guide](../../packages/compiler/README.md) describes its structure and bootstrap process. The former Python compiler has been removed; Python scripts still orchestrate builds and tests.

Generated files live in the ignored `build/solid_app/` directory:

| File | Purpose |
|---|---|
| `solid_model.goose` | Flat instance state, initializers, typed memo formulas, dependency-based updates, native HTML rendering |
| `client.goose` | Wasm entry points, snapshot acceptance, generated text/attribute bindings and disposal |
| `manifest.json` | Debugging metadata for instances, fields, dependencies, events and bindings |

To run just the frontend compiler:

```bash
scripts/gsxc examples/reactivity/Counter.gsx --out build/solid_app
```

Use the complete reactor build afterward to rebuild the matching Wasm and native server. `scripts/build-solid.py` builds the generated Wasm and a native execution fixture; `scripts/build-reactor.py` also rebuilds the server and its other demo modules. No watch/hot-reload service is implemented.

## Reactive behavior and ownership

### Unified declarations and effects

```goose
signal count = 0;
signal doubled = count * 2;
signal initial = untrack(count);

effect(doubled) { value =>
    print("Doubled: ", value);
}
```

`count` and `initial` are writable sources; `doubled` is a read-only derived signal. `untrack` is a compiler-recognized expression, not a callback in this language. It preserves the value/type but removes dependency edges. In `signal result = count + untrack(offset)`, only `count` triggers recomputation, which reads the current `offset` at that time. With no tracked dependencies, the initializer runs only once. `untrack` does not clone values or resolve pending async data.

An ordinary scalar `let` captures a read-only constant/snapshot. Reactive `let` initializers require either `signal` or explicit `untrack`; the compiler does not silently choose an accidental nonreactive read. Constants currently occupy scalar snapshot fields, but reads of them do not establish reactive dependencies.

The effect trigger is computed once on valid client activation and subsequently when its tracked dependencies become dirty. Its scalar, bounded-text or flat-record output is cached by semantic field values; an equal output suppresses the body. The bound block parameter receives that output. Other reads in the body do not subscribe. Body printing executes as generated Goose in Wasm through the generic stdout capability. Native SSR does not run these effects, and initial activation does not rewrite the DOM. Disposal prevents later executions.

Writes now stage into an owned queue and flush on a browser microtask. Multiple dispatches in the same turn share one commit and final effect pass, after DOM writes. Explicit `flush()` inside an event can publish an intermediate committed state. This closes the former synchronous-write mismatch for scalar components; async held frames and callback-form flush scopes are not implemented. [Scheduling contract](reactive-scheduling.md).

Effect bodies accept `print(...)` statements and multiple explicit cleanup registrations. Pair each scalar `i64` local initialized by an ordinary support-module helper with `cleanup(local) { handle => helper(handle); }`; calls are qualified into the selected `--support` Goose module and type-checked by Goose. Cleanup runs in reverse registration order before a changed trigger reapplies and once on disposal; equal triggers retain resources. Runtime handles are not serialized and SSR does not run effects. Arbitrary captures, cleanup-return blocks, previous-value/defer options, async triggers and dynamic ownership remain unsupported. [EffectCleanup.gsx](../../examples/reactivity/EffectCleanup.gsx) is the executable example.

Each static component instance receives distinct generated state fields and event bindings. Bare names resolve through lexical binding metadata: props are read-only expression aliases, signals/memos are reactive reads, and only signals are writable. Live prop dependencies propagate across static component boundaries and into child memos. Assignments to memos, props and unknown names are rejected. Old signal-call syntax such as `count()` is rejected with an instruction to use `count`.

The earlier `let [count, setCount] = createSignal(...)` and `let doubled = createMemo(() => count * 2)` spellings remain accepted temporarily for compatibility and lexical-updater checks; they are not the canonical example syntax. There are no implicitly generated source-level setter names for keyword declarations. The old constructor form always creates a writable source; keyword declarations infer their role from tracked dependencies. Current examples use `untrack(start)` to make initial-prop capture explicit.

Signal reads in a memo establish compiler-known dependencies. Memo declarations must follow their dependencies, making evaluation order explicit and rejecting forward references/cycles in this first subset. Conditional synchronous expressions conservatively depend on reads from both branches; this is not dynamic runtime tracking. Bare syntax does not prevent later compiler-inserted runtime tracking or async continuation instrumentation.

An ordinary assignment evaluates its expression against committed state and stages its result. Bare reads of sources and memos remain unchanged until flush. `count = count + 1` twice stages one increment; `count++` twice accumulates two increments, because compound target updates and functional updater parameters use the latest queued target value. Other operands remain committed reads. Returning a signal to its committed value cancels that queued change.

On flush, all sources commit before dependent memos settle in declaration order; then affected DOM bindings and effects publish. `latest(expression)` in an event reads a projected copy of the queued scalar state/memos without committing or running effects. `untrack` changes dependency edges, not read visibility. Source `flush()` and exported `flush()` provide explicit immediate boundaries. Native code can stage into `Writes` and call `commit`; its `apply` convenience runs one event and commits it. [Scheduling.gsx](../../examples/reactivity/Scheduling.gsx) and [native conformance](../../examples/reactivity/scheduling_native.goose) exercise the contract. Increment actions still do not expose postfix result values inside larger expressions.

The committed state has a fixed integer layout; transient pending writes live separately and are not serialized into the resumed image. There are no escaping callback objects or references into temporary Goose storage: event arrows and updater parameters lower into ordinary Goose accessing owned fields. The browser bridge copies bytes, formats platform attribute operations, forwards events and schedules/cancels a generic microtask wakeup. It stores no application signal values or memo formulas.

The native server renders HTML from the generated state and embeds the matching **104-byte** image. A schema fingerprint binds it conservatively to the source/root and compiler format. Wasm validates and resumes that image without rerunning initializers, constructing HTML or writing the initial view. Existing DOM nodes, input and focus survive activation. Events occurring before binding are not replayed.

## Supported subset and explicit limits

The default parser/backend supports component declarations, scalar-record declarations, direct key-selector functions, `signal`, scalar/record `let`, `untrack`, trailing-block effects with print statements and one explicitly registered scalar cleanup helper, JSX return expressions, keyed `For` child blocks, event-expression `latest`, event-statement `flush()` and signal-writing actions, plus transitional constructor/memo spellings. It is not a parser for arbitrary Goose modules. Stored values include `i64`, `bool`, scalar records and bounded record collections. Inline string expressions work, but stored reactive strings remain unsupported in the default resumable backend. The separate [client collection profile](client-collections.md) adds bounded UTF-8 strings and reusable runtime row templates, with explicit client-only limits. Default props are read-only live integer/record expressions, including aliases passed through components. GSX component parameters have reactive prop semantics, not ordinary by-value Goose parameters. Tracked signal initializers represent continuing derivations; untracked/constant initializers seed state once.

December 8 extension: [keyed rendering](keyed-rendering.md) adds integer/boolean records, whole-value record/collection assignments, typed live record props and explicit-selector `For` child blocks. Up to eight keyed item slots preserve local state and DOM through edits/reordering, and invalidate only changed item cells. The compiler specializes bounded row bodies; this is not general dynamic component allocation. Duplicate edits and stale row generations are rejected, and removed rows deactivate their bindings/events/print-effects. Collection `.len`/index reads and record field reads are supported. Writable field paths, nested lists, string/reference fields, general helper calls and async producers remain unsupported.

Ordinary component expansion remains static outside this bounded list slice. Recursive components, general children/render props, arbitrary dynamic mounting, general effect bodies/cleanup, imports/helper functions beyond direct key selectors, two-way form bindings, stored strings and arbitrary closures are not implemented. Intrinsic tags and attributes have an explicit small allowlist. Only click events are supported. The prototype supports at most 63 stored fields across a page, including reserved row slots; constants count toward this initial generated dirty-set/storage limit.

The generic bridge handles whole-app disposal. Independent dynamic component lifetime scopes are not generated yet. The previously tested async runtime and scoped graph remain separate conformance fixtures: **`await`, asynchronous memos and async component lowering have not been added to this language yet.** Solid 2.0 remains the behavioral reference for that next phase.

## Validation and measurements

```bash
npm test -- --solid-only
# Optional native server instrumentation:
python3 scripts/build-reactor.py --sanitize
npm test -- --solid-sanitize
```

Compiler checks reject unknown bare names, obsolete signal calls, forward memo dependencies, invalid writes/types, assignments to read-only values, invalid legacy updater shadowing, recursion, unsupported prop types/events/tags, missing props and malformed markup. A separately named `Gauge` program exercises typed signal declarations, bare conditional dependencies, all five assignment forms, and a derived read between writes; native and Wasm execution must agree. The minimal keyword-based component in `Minimal.gsx` is also compiled and executed on both targets. This prevents the tests from depending solely on the main counter's names or shape.

Browser checks run in Chromium and Firefox and verify generated SSR with JavaScript disabled, binary resumption without initial DOM writes, independent instances, derived chains, no-op updates, boolean attributes, preserved node identities/input/focus, and disposal. Repeated events reuse warmed Wasm memory in the exercised case.

Evidence: [solid-compiler-checks.json](../../results/solid-compiler-checks.json), [solid-checks.json](../../results/solid-checks.json), and optional `results/solid-sanitizer-checks.json`. Screenshot: [solid-components.png](../../results/solid-components.png).

The focused suites include 37 compiler checks, 22 generated-component checks, 15 translated-example checks, 11 unified-signal/effect checks, 14 scheduling checks and eight CLI checks. With 140 earlier checks, the separate [stream runtime's](stream-runtime.md) 62 checks and [typed tasks'](task-api.md) 74 checks, the full suite passes **383 checks**. Scheduling includes six native subcases within its compiler fixture check and Chromium/Firefox same-turn batching. Reports: [scheduling](../../results/reactive-scheduling-checks.json), [signal/effects](../../results/signal-effects-checks.json), [compiler](../../results/solid-compiler-checks.json), [CLI](../../results/goose-compiler-checks.json). Native scheduling also passes ASan/UBSan with this environment's unsupported LeakSanitizer disabled: [sanitizer evidence](../../results/reactive-scheduling-sanitizer-checks.json).

The [compiler migration report](../../results/compiler-migration.json) records historical nine-program parity before the syntax changes. Current schema fingerprints use `solid-prototype-v4` and manifests use format 4, invalidating old snapshots under changed scheduling semantics. The binary storage envelope remains version 1 and the main resumed image remains 104 bytes. Async scheduling/held-frame differences remain explicitly tracked.

The current signal-keyword two-counter module is **29,549 bytes raw / 16,211 bytes gzip**, including formatting support and diagnostic exports. The demo serves it uncompressed. JavaScript bridge and vendor helpers are additional delivery bytes. This is neither a size-optimized release nor a demonstrated application-level advantage over another framework.

## Next language work

The scalar scheduling contract and [general typed task runtime](task-api.md) are now implemented and tested. Next lower async computations into owned typed stores/continuations, then add pending/error boundaries. Extend scheduling to held async frames and views; infer wiring rather than exposing the old hand-built graph. Dynamic dependencies, richer props and component lifetimes still need explicit semantics before broader composition.

### Flat-record effects — December16

`effect(profile) { value => print(value.age); }` observes an owned flat record.
The runtime retains a prior value outside resumable state and compares each
semantic field (owned string contents, never unused storage bytes). Equal
records suppress the application; changing a name still invalidates a whole
record trigger whose body only prints the age. `effect(profile.age)` remains the
scalar alternative and is rechecked from the whole-record dependency, with
apply suppressed when the leaf is unchanged. Declared nested records now
support bounded synchronous whole-record effects and scalar nested-leaf effects
for string, boolean and integer leaves. Native SSR does not run effects.
Collections, async triggers, indexed nested paths and record-valued ordinary
helper arguments remain unsupported. Canonical sources: [RecordEffect.gsx](../../examples/reactivity/RecordEffect.gsx)
and [NestedRecordEffect.gsx](../../examples/reactivity/NestedRecordEffect.gsx).
