---
title: "Gandr and Leptos / Implementation tradeoffs"
description: "How Gandr and Leptos approach reactive Wasm: row updates, memory, browser integration, delivery size and framework scope."
eyebrow: "ENGINEERING COMPARISON / DECEMBER 9, 2026"
---

# Gandr and Leptos

Two ways to build reactive Wasm applications, with different costs and very different levels of completeness.

Our goals are faster builds than Rust, faster reactive execution than SolidJS, Svelte and Vue, simpler LLM authoring without lifetime-repair cycles, and memory safety without a large runtime or GC. These remain targets to validate. Solid 2.0 guides our behavior; Leptos guides Wasm engineering.

## Where update work happens

The recorded Leptos table stores each row label in an `ArcRwSignal<String>`. Updating that signal notifies its reactive dependents directly. The list uses keyed `For`, a cached `template!` and a selection helper. Our reference is an adapted, version-pinned benchmark entry, not every possible Leptos design.

Gandr keeps ordinary records in owned collection buffers. The compiler generates binding dependencies, keyed matching and DOM placement. The broader dirty-row implementation compares row values at commit, then processes the changed positions. Existing helpers can edit arbitrary subsets without manual notification calls.

**Gandr benefit:** plain data and compiler-generated wiring keep this authoring path small. **Cost:** draft copying, key validation and dirty discovery still scan collections. Sparse writes do not become proportional solely to the edited rows.

**Leptos benefit:** explicit per-label signals target their subscribers without discovering changed records across the list. **Cost:** that representation carries signal ownership and subscription bookkeeping. This is a different cost distribution, not evidence that either is always faster.

Leptos also offers deeply nested field tracking through [reactive stores](https://docs.rs/reactive_stores/latest/reactive_stores/). Gandr does not implement an equivalent general store. See the [Leptos signal operations](https://book.leptos.dev/reactivity/working_with_signals.html) and [keyed list guide](https://book.leptos.dev/view/04_iteration.html).

## Different paths to retained DOM

Both benchmark implementations retain keyed rows and avoid recreating their DOM for ordinary value updates. Gandr clones one static row template using compiler-generated binding paths, batches fresh values, delegates clicks and minimizes moves with a longest increasing subsequence.

Gandr owns a compact, explicit bridge protocol, which makes batching and transfer costs visible. It also means we must implement browser behavior, ownership guards and lifecycle cases ourselves. Leptos integrates with Rust's existing Wasm/browser ecosystem and supports a substantially broader component and application model.

## Memory safety does not require a GC in either stack

Goose uses compiler-managed data stacks and inline values with arena-like reclamation. The prototype rotates three owned collection buffers, retaining separate snapshots for rendered rows. This simplifies transactional edits but retains capacity and copies a draft before editing.

Rust also works without a tracing garbage collector. Leptos uses Rust ownership and reactive lifetime management; the recorded entry uses reference-counted label signals. Reference counting and reactive bookkeeping are runtime work, but they are not a tracing GC or a Go-style runtime.

Our 20,000-row admission limit and 256-byte UTF-8 fields are prototype constraints. Inline text avoids separate string ownership here, while reserving unused space and limiting content length. Leptos's Rust strings are dynamically sized. Smaller downloads do not establish lower live memory use.

## Smaller measured payload, narrower current scope

The archived table builds contain 31.9 KiB gzipped Gandr Wasm versus 70.9 KiB for Leptos 0.8.23. Including supporting JavaScript, the totals are 40.5 and 75.6 KiB. The same table workload is used, with different implementations and available framework features.

The [size table](../../website/benchmarks/README.md#wasm-size) links exact artifacts, compression settings and exclusions. These are saved builds, not a new comparison of every optimization setting. Leptos's [binary-size guide](https://book.leptos.dev/deployment/binary_size.html) documents size-oriented release profiles, compression and Wasm splitting. Our current boundary is one module per interactive page; the current build does not split independent islands or share separately compiled Wasm libraries.

## Build speed and LLM authoring are hypotheses to test

Our Goose-written GSX compiler emits Goose. Native builds pass through C; the pinned browser compiler emits Wasm directly. Small warm component builds have been quick, but a controlled cold/warm/incremental comparison with Rust/Leptos is still on the backlog.

Signals with bare reads and fewer ownership annotations aim to reduce LLM repair cycles. We have not measured authoring reliability against Rust. Leptos benefits from Rust's ecosystem, diagnostics and established tooling; Gandr still needs stronger diagnostics and editor services.

## Framework completeness is the largest tradeoff today

Leptos supports full-stack rendering, routing, server functions and hydration, including [in-order and out-of-order streaming SSR](https://book.leptos.dev/ssr/23_ssr_modes.html). Its [hydration path](https://book.leptos.dev/ssr/22_life_cycle.html) reuses server DOM while setting up client reactivity.

Gandr has a bounded scalar/keyed resumption proof, a native reactor, explicit task/output runtimes and static filesystem routing. These foundations are separate: the optimized runtime-sized collection profile has no SSR/resumption, nested lists or row-local state. The separate scalar async-function profile now generates native/Wasm continuations. Automatic async signal lowering supports bounded static child lifetimes, independent updates, coherent shared changes and completed SSR/resumption. See [async ownership](concepts/ownership.md). Bounded conditional mounting and async boundaries have dedicated compiler profiles; general streaming SSR and nested stores are not supplied by those profiles.

These comparisons cover the implemented compiler profiles. Leptos addresses a wider class of applications. The [benchmarks page](../../website/benchmarks/README.md) reports the saved table results; it does not establish full-stack parity or a universal winner.

[Implemented optimizations and measured results →](https://github.com/tobytraylor/gandr/blob/main/docs/design/collection-dirty.md)
