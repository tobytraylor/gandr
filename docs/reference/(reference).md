---
title: "Reference / Gandr"
description: "Precise syntax, supported behavior and current compiler limits."
eyebrow: "REFERENCE"
---

# Reference

Precise syntax, supported behavior and current compiler limits.

## Language
Read [signal](signal.md), [let / var](bindings.md), [text and inputs](text.md), [async / await](async.md) and [effect](effect.md) for Gandr's authoring forms. Bare signal reads and Goose trailing blocks are canonical; this is not a JavaScript compatibility layer.

## Reactive operations
[untrack](untrack.md) creates a snapshot read. [flush](flush.md) publishes staged event writes. [latest](latest.md) previews queued values without publishing. Each has explicit async-profile limits.

## Components and content
See [components and props](components.md), [For](for.md), [Title / Meta](head.md), [route files](routing.md) and [Markdown templates](markdown.md). The current compiler profiles are bounded and not interchangeable feature supersets.

## Read alongside working examples
Reference entries link to actual checked sources. The [Learn guides](../learn/index.md) explain how the pieces fit. Our Learn/Reference organization takes inspiration from [Solid's documentation](https://docs.solidjs.com/); API names and capability claims here describe Gandr's own implementation.

For a first pass through the system, follow the [learning path](../learn/learning-path.md),
or use the compact [Gandr by Example](../learn/by-example.md) tour. Use the
[glossary](../learn/glossary.md) to distinguish storage lifetimes, reactive
owners, tasks and the supported boundary profiles.
