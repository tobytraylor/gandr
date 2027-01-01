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

## History and use of AI

I want to be clear about how Gandr was made. I've used OpenAI Codex to
implement Gandr and write its documentation, and I've steered the design
through that work.

For years I'd wanted to build a full-stack language with native signals,
native compilation, and easier lifetime management than Rust. I wanted
components to be a first-class concept on the server too, so the server
could make optimization and caching decisions based on what it knew about
them. I also wanted an arena memory model that fit the life of a request.

Over six months, off and on, I hand-wrote a compiler in Rust for a language
based on [Borgo](https://borgo-lang.github.io/). The idea was to get Rust's
safety without having to write lifetimes. It transpiled to Go and used Go's
standard library. It was a ton of work.

After using AI on several other projects, I realized I might actually be
able to build this thing. Then [Goose](https://aardappel.github.io/goose/)
arrived, and it was a match made in heaven. The memory model, the language
features, the syntax. The dream was reborn, and I've spilled a decade of
experience with full-stack frameworks and languages into Gandr.

Everything I've pulled from other projects comes out of respect and love.
I admire the decisions [Greg Johnston](https://bsky.app/profile/gbj.dev)
made with [Leptos](https://leptos.dev/) and
[Ryan Carniato](https://x.com/RyanCarniato) made with
[SolidJS](https://www.solidjs.com/), and I've had a lot of joy using both.
I wanted something between them all. As fast as Rust, without the slow builds and lifetime
annotations. The grace of SolidJS's signal model, without the mess of
developing in the JavaScript package world.

I hope I've documented where the ideas came from. I remember SolidJS doing
a great job of saying, “We got this idea from here.” I'm trying to follow
in those footsteps. I wanted to finally build the thing that's been stuck
in the back of my head for years, now that I'm no longer slowed down by my
measly 0.8× developer speed.

So many props to [Wouter van Oortmerssen](https://x.com/wvo), whose creation
of Goose reignited my vision and sparked me to go do this.
[Goose's history and use of AI](https://aardappel.github.io/goose/index.html#history--use-of-ai).

*Toby Traylor*
