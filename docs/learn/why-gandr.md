---
title: "Why Gandr / Gandr"
description: "A full-stack reactive framework with first-class signals, native compilation and a memory-safe Goose foundation."
eyebrow: "GETTING STARTED"
---

# Why Gandr

A full-stack fine-grained reactive framework with signals as a first-class language construct, native server binaries and WebAssembly clients. Gandr is based on Goose.

We had been waiting for a language like Goose to build a full-stack framework
like Gandr on top of. Its concise language, native compilation and checked
memory model gave us that foundation. Read [Why Goose](why-goose.md) for the
language choices behind the framework.

## What Gandr gives you

- **First-class signals.** Declare writable state or a derived value with [`signal`](../reference/signal.md), read it by name, and let the compiler connect updates.
- **One full-stack application model.** Author GSX components and typed server functions for both native rendering and reactive browser updates.
- **Native compilation.** Goose compiles server logic to a native executable; its Wasm toolchain builds the browser client.
- **Async work and visible boundaries.** Independent server calls run concurrently. [`Loading`](../reference/loading.md), [`Errored`](../reference/errored.md) and [`Reveal`](../reference/reveal.md) coordinate readiness, recovery and display order.
- **Concise authoring for people and LLMs.** A small language surface and compiler feedback are design priorities.

This is an experimental framework with bounded implemented profiles. See [Features](../../README.md), the [complete dashboard sample](../../examples/apps/dashboard/README.md) and [Roadmap](../design/release-plan.md) for current scope.

## Goals and guidance

We aim for fast reactive execution, builds faster than Rust/Leptos and concise code that agents can author reliably. Those are goals to validate. Solid 2 guides reactive behavior; Leptos informs Wasm engineering. Goose’s benchmark claims are its own results, not Gandr measurements.

Goose supplies the underlying memory model. Gandr’s compiler, runtime and native/browser integrations still require their own validation. Follow the [benchmarks](../../website/benchmarks/README.md) and [Learn guide](index.md) for evidence and examples.
