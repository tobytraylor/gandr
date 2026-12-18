# i18n and GSX integration probe (B229)

Status: implemented as a bounded ordinary-Goose package bridge on December16
through B262/B263. The canonical source is `examples/i18n_gsx/Component.gsx`;
`scripts/build-i18n-gsx.py` executes native/Wasm proofs and the live
`/docs/examples/i18n-messages` preview switches locale and plural count.
Ordinary generated `messages::welcome` and `messages::inbox` calls run directly
in GSX through checked scalar/enum/text imports. No JavaScript translation engine
is used. See [the current module contract](application-modules.md) and
`build/away-dec16/site-increments.json` for browser/source evidence.

The blocked probe and alternatives below are historical context, superseded by
that implementation. Broader localization remains open under B166.

The optional i18n package already generates ordinary Goose functions such as:

```goose
messages::welcome(messages::Locale.es, "Ada")
messages::inbox(messages::Locale.en, count)
```

Those calls compile and execute natively and as standalone Wasm. The first
attempt at a real GSX locale example exposed a concrete limitation: the
default GSX profile has no way to import a generated Goose module or call a
typed generated function that returns bounded text from a rendered expression.
`--support` is currently restricted to profile-specific helper modules (for
example effects, collections and async capability support), and an effect
helper cannot return a rendered value. A minimal GSX call therefore fails
during parsing/lowering rather than silently becoming a JavaScript call.

This is intentionally recorded as a blocker instead of duplicating the
message implementation in GSX. The eventual integration must preserve:

- the generated catalog as the one message source;
- typed locale and argument checking;
- bounded owned UTF-8 text and escaping at the render boundary;
- matching native SSR and browser-Wasm behavior/resumption;
- source hashes and generated-module provenance in the build manifest; and
- explicit errors for unsupported locale/message calls.

Two bounded alternatives remain open for a later B099/B229 design decision:

1. Ordinary Goose imports with compiler-discovered signatures. The GSX build
   would resolve a declared generated module, check its function signatures and
   emit native/Wasm linkage from the same source hash.
2. An explicit external capability declaration for pure message functions.
   This would need a documented purity contract, bounded-text ownership and
   error behavior, plus native/Wasm adapter linkage. It must not become a
   general unchecked foreign-function escape hatch.

Neither alternative selects new authoring syntax, implicit locale state,
request locale lookup, ICU expansion or a JavaScript translation runtime.
Until one is accepted and implemented, the package's existing Goose examples
remain the truthful integration surface; no GSX locale-picker preview is
claimed.
