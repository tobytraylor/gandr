# GANDR-M013: extern declaration in a portable imported module

M013 means that a portable imported Goose module declares an `extern` function.
An external function needs a host implementation, even for a pure operation.
Gandr's portable helper import does not wire that host boundary into shared
GSX/Wasm code.

Bad:

```goose {"mode":"skip","reason":"requires the portable imported-module context supplied by the focused diagnostic fixture"}
namespace helpers;

extern fn addOne(value: i64) -> i64;
fn use(value: i64) -> i64 { return addOne(value); }
```

Correct for a portable helper:

```goose {"mode":"skip","reason":"requires the portable imported-module context supplied by the focused diagnostic fixture"}
namespace helpers;

fn addOne(value: i64) -> i64 { return value + 1; }
fn use(value: i64) -> i64 { return addOne(value); }
```

If the operation genuinely performs native I/O, keep it behind Gandr's
established native-only capability or server-function boundary and call it
through that supported adapter contract. Adding `server` or `extern` to an
arbitrary portable helper does not make a native import safe for the browser,
and this diagnostic does not introduce a new host-binding API.

M013 is separate from native build sidecars and `.build` package metadata;
those have their own diagnostic and repair path. It also does not claim that
`extern` is invalid in every Goose program. The restriction applies when the
module is being admitted as a portable imported helper for shared Gandr
analysis.
