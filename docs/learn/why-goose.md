---
title: "Why Goose / Gandr"
description: "The Goose language choices that make it the foundation for Gandr."
eyebrow: "GETTING STARTED"
---

# Why Goose

Goose gives Gandr native compilation and compile-time memory checks without
requiring explicit lifetime annotations.

- **Data stacks.** The compiler organizes dynamic storage into data stacks.
  Storage owned by a scope can be reclaimed together when that scope ends.
- **Inline values.** Records, strings and nested arrays can occupy contiguous
  storage. Some variable-sized arrays need a separate index for random access.
- **Checked references.** References to elements can remain valid as supported
  containers grow. Typed relative links keep self-contained data compact and
  can be validated when loaded.
- **Native compilation.** Goose emits C and supports calls to C. Gandr uses
  that native path on the server and the Goose Wasm toolchain in the browser.

Try the [Goose foundation lesson](goose.md) to run a first program and learn
how Goose stores array data. These design choices come from the Goose authors. Their
[language overview](https://aardappel.github.io/goose/index.html#why-goose)
and [reference](https://aardappel.github.io/goose/docs/reference.html) cover
the rest of the language, including storage and ownership constraints.

For a source-first walkthrough of the language features, continue with the
[Goose feature guide](goose/features.md) and its lessons on
[memory and arrays](goose/memory-and-arrays.md),
[control flow and errors](goose/control-flow-and-errors.md), and
[generics and interoperability](goose/generics-and-interop.md).
