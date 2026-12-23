# GANDR-M015: unsupported imported top-level declaration

Portable helper discovery accepts the supported namespace, import, fieldless
enum, bounded struct and function declarations. M015 marks a top-level token
outside that contract. Native Goose may support the declaration; that does not
make it part of Gandr's portable reactive helper bridge.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;
var base: i64 = 41;
fn value() -> i64 { return base + 1; }
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper context supplied by the focused diagnostic fixture"}
namespace helpers;
fn value(base: i64) -> i64 { return base + 1; }
```

Keep application state in its declared GSX owner and pass the value explicitly
to the helper. The corrected caller supplies that argument. An imported mutable
global is not a tracked signal and changing it cannot establish a reactive
dependency. This restriction is not a complete static purity proof of helper
bodies. For native-only work, use the established capability boundary rather
than disguising a global as a portable function.
