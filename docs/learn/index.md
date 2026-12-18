---
title: "Meet Gandr / Documentation"
description: "Learn Gandr signals, compilation, runtime foundations and local setup."
eyebrow: "START HERE / EARLY PREVIEW"
---

<a id="introduction"></a>

# Meet Gandr

A signal-native language experiment for complete websites: native backend binaries, reactive WebAssembly clients, and code you can keep in your head.

Gandr is based on the Goose programming language. Start with the [Goose examples below](#goose-start), then move on to Gandr signals and components. You can learn the foundations here without leaving the page.

For a guided order, follow the [learning path](learning-path.md). The [glossary](glossary.md) explains the language and runtime terms, with current implementation limits.

Goose stores dynamic values inline on compiler-managed data stacks and reclaims their storage when the owning scope ends. These data stacks are distinct from the ordinary function-call stack. Gandr adds reactive signals and full-stack component machinery on that foundation.

<a id="motivation"></a>

## Why this exists

People and LLM coding agents both benefit from a small, coherent authoring model. We want concise code, clear types, actionable errors and fast feedback, while retaining efficient deployment.

**Design assertion:** Static types, compiler checks and lint rules give agents guardrails to catch and repair mistakes while writing code. We want fast, thorough feedback with source locations, clear explanations and supported fixes. Current diagnostics include source locations and supported-syntax guidance; this preview does not provide full lint coverage.

Goose supplies the language and memory foundation. Solid 2.0 guides reactive behavior. Leptos informs Wasm engineering. Par inspires dependency-driven concurrency and scoped work.

Fewer repair cycles and smaller complete applications are goals to evaluate, not established advantages over other languages.

<a id="goose-start"></a>

## Getting started with Goose

These examples adapt ideas from the Goose project's [Goose, by example](https://aardappel.github.io/goose/docs/tutorial.html) tutorial. Their source is compiled and run during this site's build; the code and verified output below are generated from that same source.

### Values and functions

Functions use typed parameters. A `let` binding cannot be reassigned; a `var` binding can. Neither makes an object's contents read-only by itself.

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

#### Values output

<!-- gandr:example {"ref":"DocGooseBasicsOutput"} -->
```text
answer=42 count=1
```
<!-- /gandr:example -->

### Inline strings and scope-owned storage

The outer array holds byte strings inline. Storage belongs to the enclosing scope and is reclaimed when that scope ends.

<!-- gandr:example {"ref":"DocGooseInline"} -->
```goose
import std;

fn main() {
    {
        var labels: u8[][>..] = [];
        for index in 3 { labels.push(str("page-", index)); }
        print(labels);
    }
    print("scope finished");
}
```
<!-- /gandr:example -->

#### Scope output

<!-- gandr:example {"ref":"DocGooseInlineOutput"} -->
```text
["page-0", "page-1", "page-2"]
scope finished
```
<!-- /gandr:example -->

### References that survive array growth

The `.=` binding keeps a reference to the first entry while the array grows. Goose checks its lifetime without manual lifetime annotations.

<!-- gandr:example {"ref":"DocGooseReferences"} -->
```goose
import std;

struct Entry { value: i64 }

fn main() {
    var entries: Entry[>..] = [];
    let first .= entries.push(Entry { value: 1 });
    for value in 2..10 { entries.push(Entry { value: value }); }
    first.value += 10;
    print(entries[0].value);
}
```
<!-- /gandr:example -->

#### Reference output

<!-- gandr:example {"ref":"DocGooseReferencesOutput"} -->
```text
11
```
<!-- /gandr:example -->

Goose's data stacks are distinct from the ordinary function-call stack. These are ordinary Goose programs; Gandr's current GSX parser supports a bounded subset and adds signals and component authoring.

Credit: adapted from the Goose project's Apache-2.0 tutorial, with changed names, values and complete entry points. For more background, see [Why Goose](https://aardappel.github.io/goose/index.html#why-goose), [Features](https://aardappel.github.io/goose/index.html#features) and the [original tutorial](https://aardappel.github.io/goose/docs/tutorial.html).

<a id="state"></a>

## State is a language concept.

<!-- gandr:example {"ref":"ExampleIntroCounterPlayer"} -->

**`website/snippets/Counter.gsx`**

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

A declaration with tracked inputs becomes a read-only derivation. Use [`untrack(start)`](../reference/untrack.md) to seed independent writable state from a value without following it.

Effects use Goose trailing blocks. The implemented scalar slice separates tracked computation from untracked action:

<!-- gandr:example {"ref":"DocEffectSource"} -->
```gsx
effect(doubled) { value => print(value); }
```
<!-- /gandr:example -->

Effects can register multiple scalar cleanups through an ordinary Goose support module. Cleanup runs in reverse registration order before a changed trigger reapplies or on disposal; equal values retain resources. This synchronous slice does not support general captures or async cleanup.

Code shown here is generated from the same authored source checked during the website build. See [the contributor guide to checked documentation](../contributing/documentation.md) or [executable documentation comments](../../examples/documentation/Samples.goose). Native/Wasm compilation and browser UI tests are distinct checks.

## One authoring model. Two targets.

The GSX compiler is written in Goose. It produces shared Goose model code and target entry points. Upstream Goose and a C compiler build native executables; the pinned goose-to-wasm compiler builds browser Wasm.

A thin JavaScript host provides browser capabilities. Signals, derived formulas and event decisions execute in Goose-generated Wasm.

The new component-output runtime immediately creates an owned instance and output handle. Children can progress independently, and the renderer can publish placeholders and late content. These output scopes are distinct from Goose memory regions.

## What works, and what is next.

This is an experimental developer preview. The [Features](../../README.md) page lists current capabilities; the [roadmap](../design/release-plan.md) keeps release plans separate.

- Scalar signals, derived values, static GSX components and live integer props.
- Native SSR, generated Wasm bindings and bounded binary resumption proofs.
- Typed task start/join, deadlines, cancellation and stale-completion protection.
- Initial time-based stream operators and bounded component-output producers.

A first scalar async-function compiler now generates owned continuations for native and Wasm. [Read and run the example →](../../examples/async/Parallel.gsx)

A separate bounded async signal profile now retains coherent views while user-defined functions resolve, with completed SSR and no-refetch resumption. [Read and run the async component →](../../examples/async/Signals.gsx)

A first typed server-function profile now generates native calls and browser POST references. [Read and run the server-function example →](../../examples/server_functions/Server.gsx)

Bounded async components support [Loading](concepts/loading.md), [Errored](concepts/errored.md) and [Reveal](concepts/reveal.md) with documented composition limits. Static filesystem routing and per-page Wasm builds drive this site. The separate component-output examples use explicit producer frames; the GSX server returns completed HTML.

[GSX components ↗](../../examples/reactivity/Counter.gsx) · [Typed tasks ↗](../../packages/runtime/tasks/job_model.goose) · [Event streams ↗](../../packages/runtime/streams/demo.goose) · [Progressive output ↗](../../packages/runtime/output/demo.goose)

## Build the site locally.

The pinned development setup targets Linux x64. Install a C toolchain, Python 3, pkg-config and libuv development files. Run these commands from the project root:

```text
bash scripts/install-toolchain.sh
make build
make run
```

Open `http://127.0.0.1:5575/`. The landing page and this notebook are discovered from separate `website/routes/` files and share [components.gsx](../../website/components.gsx).

For the complete regression suite, also build the original experiments and install the browser test dependencies:

```text
make build
npm ci
npx playwright install chromium firefox
npm test
```
