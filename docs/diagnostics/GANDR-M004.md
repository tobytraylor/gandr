# GANDR-M004: unsupported imported type or empty async enum

M004 means that a qualified imported type is not available at the reported
source position, or that an imported enum has no representable ordinal in an
async, async-view or action frame signature.

For an unknown constructor, import the defining Goose module and use its
declared qualified name. These excerpts assume `helpers.goose` declares
`Profile { count: i64, label: u8[..16] }`; the focused diagnostic test supplies
that module.

Bad:

```gsx {"mode":"skip","reason":"requires the helper module context supplied by tests/unknown_imported_record_diagnostic.py"}
import helpers from "./helpers";
fn App() {
    let value = helpers::Missing { count: 1 };
    return <p>{value.count}</p>;
}
```

Correct:

```gsx {"mode":"skip","reason":"requires the helper module context supplied by tests/unknown_imported_record_diagnostic.py"}
import helpers from "./helpers";
fn App() {
    let value = helpers::Profile { count: 1, label: "ready" };
    return <p>{value.count}</p>;
}
```

For an unsupported imported signature, use one of the admitted scalar,
bounded-text, or supported record forms. An empty enum may remain ordinary
Goose metadata, but it cannot be placed on an async frame signature because it
has no valid ordinal. Add at least one declared member, or keep that type out
of the GSX signature:

```goose
enum Mode { cold, warm }
fn read(mode:Mode) -> i64 { return 0; }
```

The async, async-view and action profiles apply this boundary to records that
contain an empty enum as well. This is a representability restriction, not a
global ban on empty Goose enum declarations and not a general RPC or browser
type-export system.

The same rule applies to parameters and results of local synchronous GSX
helpers in those profiles. Their generated calls must construct a declared
member when crossing the frame boundary. An unused empty declaration remains
valid; adding a dummy integer argument does not make an empty enum result
representable.
