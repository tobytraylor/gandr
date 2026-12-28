---
title: "Shared Goose helpers / Gandr"
description: "Reuse pure ordinary Goose helpers through a checked transitive package closure."
eyebrow: "BUILDING APPS"
---

# Shared Goose helpers

Keep reusable calculations in ordinary Goose files while GSX tracks their complete source dependency graph.

## Import a helper package



The [transitive helpers example](../../../examples/modules/transitive/App.gsx) uses the actual checked-in
source. Its `helpers/math.goose` imports the next helper with
`import detail from "./detail";`, and calls `detail::triple(value)`. The
package files live at `examples/modules/transitive/helpers/math.goose` and
`helpers/detail/detail.goose`; they are not copied into the documentation.

<!-- gandr:example {"ref":"ExampleTransitiveHelpersPlayer"} -->

**`App.gsx`**

```gsx
import math from "helpers";

fn App() {
    signal value = 7;
    signal result = math::triple_plus_one(value);
    return (
        <section>
            <button onClick={() => value++}>Increment</button>
            <p>{result}</p>
        </section>
    );
}
```


**`helpers/math.goose`**

```goose
namespace math;
import detail from "./detail";

fn triple_plus_one(value: i64) -> i64 {
    return detail::triple(value) + 1;
}
```


**`helpers/detail/detail.goose`**

```goose
namespace detail;

fn triple(value: i64) -> i64 {
    return value * 3;
}
```
<!-- /gandr:example -->

## What the compiler checks

The compiler walks the relative helper closure during compilation. It checks
each namespace and signature, rejects missing files and cycles, and records the
raw-byte SHA-256 of every dependency in the manifest. Editing `detail.goose`
therefore invalidates the generated page even when the GSX entry file is
unchanged.

This portable slice is intentionally narrow. Helpers may use `std` and other
relative helpers, but mutable globals, extern/native declarations, native
`.build` sidecars, compile-time capabilities such as `embed_file`, unsupported
types and non-relative application imports are rejected anywhere in the
closure. Keep reactive helpers side-effect-free by convention. Native roots
still import each package they call directly because that is how Goose package
resolution works.

See [shared modules and Goose helpers](modules.md) for GSX imports,
records and the current supported value shapes.


## Repair a helper contract one layer at a time

The [helper import and diagnostic walkthrough](/learn/examples/helper-imports)
keeps the error and correction beside each other. Start with the authored
import path: the compiler must find the helper before its fields or function
body can be checked. Then align the namespace and portable package metadata,
check the declared value shape, and follow the dependency graph.

A missing path, a mismatched namespace, an unsupported imported field and a
cyclic helper dependency are different repairs. The walkthrough keeps their
source cases and offline diagnostic guides directly accessible rather than
presenting each as another tiny application.

The final [local synchronous helper case](/learn/examples/helper-imports#sync-helper-diagnostics)
uses the standalone async compiler profile. Its supported local operations are
narrower than ordinary imported portable Goose; changing an import spelling
cannot make an unsupported local record operation valid. Follow that case's
supported async repair instead of assuming all helper profiles are equivalent.
