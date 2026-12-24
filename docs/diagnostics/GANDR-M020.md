# GANDR-M020: conflicting Goose package identity

One package must keep one alias throughout the compilation, and one alias cannot name different packages. The alias must also agree with the package namespace and entry filename. A second spelling is not a visibility or native-role escape hatch.

The examples assume `http.goose` imports `helper` from `./helper`, with the
resource operations declared in the page. Both packages are real source files
in the package-identity teaching group.

Bad:

```gsx {"mode":"skip","reason":"requires the actual http and helper package context supplied by the focused diagnostic fixture"}
import http from "./http";
import other from "./helper/helper.goose";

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

Remove the redundant conflicting import, as below. For genuinely different packages, give their namespaces, entry files and imports distinct consistent identities. Do not rename only the import and leave a mismatched namespace.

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
conflicting import path in the importer. For a transitive conflict, that is the
import statement in the helper that introduced the second identity, not an
arbitrary declaration inside the package. A null location remains possible
when the import graph has no trusted authored span; use the code and repair hint
to inspect the graph in that case.

The correction does not add exports, package registries, browser capability
access or a new resource ownership rule. Separate portable and resource
examples are separate compilations, not two roles combined in one application.
