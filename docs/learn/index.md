---
title: "Meet Gandr / Documentation"
description: "Learn Gandr signals, compilation, runtime foundations and local setup."
eyebrow: "START HERE / EARLY PREVIEW"
---

<a id="introduction"></a>

# Meet Gandr

A signal-native language experiment for complete websites: native backend binaries, reactive WebAssembly clients, and code you can keep in your head.

Gandr is based on the Goose programming language. Start with the [Goose foundation lesson](goose.md), then move on to Gandr signals and components. This overview connects those ideas to a reactive interface.

For a guided order, follow the [learning path](learning-path.md). The [glossary](glossary.md) explains the language and runtime terms, with current implementation limits.

Goose stores dynamic values inline on compiler-managed data stacks and reclaims their storage when the owning scope ends. These data stacks are distinct from the ordinary function-call stack. Gandr adds reactive signals and full-stack component machinery on that foundation.

<a id="motivation"></a>

## Why this exists

People and LLM coding agents both benefit from a small, coherent authoring model. We want concise code, clear types, actionable errors and fast feedback, while retaining efficient deployment.

**Design assertion:** Static types, compiler checks and lint rules give agents guardrails to catch and repair mistakes while writing code. We want fast, thorough feedback with source locations, clear explanations and supported fixes. Current diagnostics include source locations and supported-syntax guidance; this preview does not provide full lint coverage.

Goose supplies the language and memory foundation. Solid 2.0 guides reactive behavior. Leptos informs Wasm engineering. Par inspires dependency-driven concurrency and scoped work.

Fewer repair cycles and smaller complete applications are goals to evaluate, not established advantages over other languages.

<a id="goose-start"></a>

## Start with the language foundation

Gandr adds signals and components to ordinary Goose. Start with
[Getting started with Goose](goose.md) for typed functions and bindings, a
compile-time scope error, and references that remain valid as an array grows.
That lesson owns the complete programs and their checked output; this overview
shows how the foundation connects to a reactive interface.

Use the [Quick start](quick-start.md) to install the SDK and run a project, or
[Your first component](first-component.md) to begin with the smallest UI.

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

## Contributing

To work on Gandr itself or its documentation website, see
[Building Gandr and the website](../contributing/development.md). Application
developers can continue with [Quick start](quick-start.md).
