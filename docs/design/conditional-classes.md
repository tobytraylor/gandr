# Conditional class values: first compiler slice

Toby accepts Solid2's class object/array model, December15 (B204). Canonical
GSX uses `class={{ active: isActive }}` with bare boolean signal reads; combine
base strings and inline objects in class arrays, including nested arrays.
Literal keys can be identifiers or quoted strings containing several tokens.
This introduces no `classList`/`class:` alias and no general map value type.

The parser represents anonymous class maps explicitly. Default GSX lowering
checks boolean conditions and builds per-key dependencies; native rendering
escapes the initial class text. Generated Wasm calls the generic `host_class`
capability for dirty conditions. The bridge toggles only differing tokens and
records actual changes in `metrics.classWrites`; it preserves unrelated DOM
classes. Initial resumption makes no class writes because SSR already emitted
the validated state. Existing write staging and publication rules apply.

Current limits: inline static strings/objects/arrays in the default synchronous
profile; tokens must be unique across the composed value. Overlapping strings
or keys reject instead of implementing Solid's merged duplicate-token semantics.
Dynamic keys, arbitrary runtime class maps, broader profile conformance and
duplicate-token merging remain follow-ups. Numeric/string truthiness is not a
Goose condition: author an explicit boolean expression. Conditional classes do
not validate stylesheet selectors, CSS custom-property requirements or providers;
those stay design work under B092/B084.

The canonical source is `examples/reactivity/ConditionalClasses.gsx`, with its
real stylesheet alongside it. The core build copies the stylesheet for serving;
the Code viewer exposes both files. `tests/conditional_classes.py` exercises
native SSR, compilation and representative diagnostics. `tests/core_examples.mjs`
executes the actual generated native/Wasm models, staged writes, completed
resumption, token updates, unrelated-class retention, CSS appearance and the
real documentation player in Chromium/Firefox. Source plans and browser receipts
use the existing canonical publication validator.

References: [Solid2 class](https://docs.solidjs.com/reference/solid-web/jsx-properties/class/)
and the [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md).
This adapts their model to typed Goose conditions; it is not full class-value
or framework compatibility.
