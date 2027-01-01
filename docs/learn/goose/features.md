---
title: "Goose features / Gandr"
description: "A concise guide to the Goose features that shape Gandr applications."
eyebrow: "GETTING STARTED / GOOSE"
---

# Goose features that shape Gandr

Goose is a native systems language with a small runtime and a data-stack
memory model. Gandr uses Goose for the server, the compiler and browser Wasm,
so these language choices are part of the framework's programming model.

| Goose feature | What it means while building Gandr |
| --- | --- |
| [Data stacks](https://aardappel.github.io/goose/index.html#one-memory-model-data-stacks-freed-at-scope-exit) | Scope-owned dynamic values are reclaimed by restoring stack tops. |
| [Inline nested values](https://aardappel.github.io/goose/index.html#nested-data-stays-inline) | Records, strings and arrays can stay contiguous. |
| [Checked references](https://aardappel.github.io/goose/index.html#safe-references-no-annotations) | The compiler checks that references and slices stay within their owners' lifetimes. |
| [Fixed and variable enums](https://aardappel.github.io/goose/index.html#enums-in-two-sizes) | Choose a common size for a type or pack each value using the size of its variant. |
| [Typed links](https://aardappel.github.io/goose/index.html#links-narrower-than-pointers) | Records in an array can link to one another with relative offsets. |
| [In-place construction](https://aardappel.github.io/goose/index.html#in-place-construction) | Functions can build results directly at the caller's destination. |
| [`return … from`](https://aardappel.github.io/goose/index.html#returning-errors-across-calls) | A helper can return a value from an enclosing call several frames up. |
| [Generics and blocks](https://aardappel.github.io/goose/index.html#generics-and-function-blocks) | The compiler specializes calls for concrete types and function blocks. |
| [Separate workers](https://aardappel.github.io/goose/index.html#threads-with-no-shared-memory) | Workers have independent state and exchange values through typed queues. |
| [C interop](https://aardappel.github.io/goose/index.html#compiling-to-and-calling-c) | Goose emits C and can call native libraries. |

The focused lessons explain these ideas with examples. Start with
[values and types](values-and-types.md), then read [memory and arrays](memory-and-arrays.md),
[control flow and errors](control-flow-and-errors.md), and
[generics and interoperability](generics-and-interop.md).

## Why Gandr uses Goose

Gandr needs a backend that can render request-owned data efficiently and a
browser language that preserves the same typed semantics in Wasm. Goose's
stack ownership, inline values, checked references and native compilation make
that combination possible. Gandr adds components, signals, async profiles and
server boundaries on top of the language.

See Gandr's [performance notes](/performance) for measured results. The Goose
authors describe their broader motivations in
[Why Goose](https://aardappel.github.io/goose/index.html#why-goose).

## Full upstream coverage

This site focuses on the features most relevant to Gandr authoring. For
advanced topics, see the [upstream reading list](generics-and-interop.md#topics-this-guide-leaves-upstream).
For a full language overview, use the Goose
[feature overview](https://aardappel.github.io/goose/index.html#features),
[tutorial](https://aardappel.github.io/goose/docs/tutorial.html),
[reference](https://aardappel.github.io/goose/docs/reference.html), and
[specification](https://aardappel.github.io/goose/docs/goose_spec.html).
