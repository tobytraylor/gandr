# GANDR-M022: native and portable package roles mixed

A package cannot serve both as an ordinary portable helper and as part of a native resource-adapter closure in the same Gandr page compilation. This applies to transitive dependencies even when the leaf contains only ordinary scalar functions. Import order does not make the mix valid.

The examples assume `http.goose` imports `helper` from `./helper`, with the
resource operations declared in the page. Both packages are real source files
in the package-identity teaching group.

Bad:

```gsx {"mode":"skip","reason":"requires the actual http and helper package context supplied by the focused diagnostic fixture"}
import helper from "./helper";
import http from "./http";

resource R {
    issuer http::open() -> R;
    consume http::read(R) -> i64;
    cleanup http::close(R) -> bool;
}

fn App() {
    let body = http::open();
    let value = http::read(body);
    return
    <p>{value}</p>
    ;
}
```

Choose one role for the package in that compilation. Below, the page keeps the resource-adapter path and removes the direct portable import. Alternatively, use the separate portable-only source example without the adapter.

Correct:

```gsx {"mode":"skip","reason":"requires the actual http and helper package context supplied by the focused diagnostic fixture"}
import http from "./http";

resource R {
    issuer http::open() -> R;
    consume http::read(R) -> i64;
    cleanup http::close(R) -> bool;
}

fn App() {
    let body = http::open();
    let value = http::read(body);
    return
    <p>{value}</p>
    ;
}
```

When trusted provenance is available, the diagnostic location points to the
conflicting portable/native import path in the importer. For a transitive
conflict, that is the helper import that introduced the mixed role, not an
arbitrary declaration inside the package. A null location remains possible
when the import graph has no trusted authored span; use the code and repair hint
to inspect the graph in that case.

The correction does not add exports, package registries, browser capability
access or a new resource ownership rule. Separate portable and resource
examples are separate compilations, not two roles combined in one application.
