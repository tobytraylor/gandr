---
title: "Why Gandr / Gandr"
description: "A full-stack reactive framework with first-class signals, native compilation and a memory-safe Goose foundation."
eyebrow: "GETTING STARTED"
---

# Why Gandr

Gandr brings fine-grained reactivity to [Goose](why-goose.md). Write a GSX
component once for native server rendering and reactive WebAssembly in the
browser.

- Declare state with [`signal`](../reference/signal.md). The compiler tracks
  which values and DOM bindings depend on it.
- Start independent async calls together. Use [`Loading`](../reference/loading.md),
  [`Errored`](../reference/errored.md) and [`Reveal`](../reference/reveal.md) to
  control what the user sees as results arrive.
- Fix errors at their source with [structured diagnostics and repair cards](../reference/compiler.md#build-and-check).
  Concise code and actionable compiler feedback help people and coding agents
  work in the same codebase.

Solid 2 guides the reactive model. Leptos informs the Wasm engineering.
Gandr is a developer preview. See [Features](/features) for supported profiles,
the [dashboard](/samples/dashboard) for a complete example, and
[Benchmarks](/benchmarks) for measured results.
