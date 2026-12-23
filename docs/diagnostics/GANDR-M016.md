# GANDR-M016: imported Goose namespace identity

M016 means that a portable Goose helper omits its required namespace, repeats
the declaration, or declares a namespace that does not match the alias used to
import its file. Gandr uses this identity to keep qualified types
and functions nominal and unambiguous. The namespace is read from the imported
Goose source; the diagnostic is anchored there, not at an invented call site.
When the namespace is absent, the location marks the start of the helper as
the insertion point. Changing the importing caller does not move that location.

Bad:

```goose {"mode":"skip","reason":"requires the caller and imported helper package context supplied by the focused diagnostic fixture"}
namespace actual_helpers;

fn addOne(value: i64) -> i64 { return value + 1; }
```

with the caller retaining the import alias and file stem:

```gsx {"mode":"skip","reason":"requires the caller and imported helper package context supplied by the focused diagnostic fixture"}
import helpers from "./helpers";
fn App() { return <p>{helpers::addOne(1)}</p>; }
```

Correct:

```goose {"mode":"skip","reason":"requires the caller and imported helper package context supplied by the focused diagnostic fixture"}
namespace helpers;

fn addOne(value: i64) -> i64 { return value + 1; }
```

Keep the caller alias and file path, then correct the namespace declaration to
match. Renaming only the import alias is not a general repair: if the source
file is intended to remain `helpers.goose`, its declared namespace and the
qualified names used by callers must be changed consistently. M016 does not
introduce an aliasing system or change Goose's ordinary namespace rules.

Declare the namespace once per helper file. If it is repeated, remove the
extra declaration; that M016 location points to the second namespace name.
Repeating the same matching name is still invalid ordinary Goose. A later
matching declaration cannot repair an earlier mismatched declaration. Imports
of separate helper files may each have their own namespace as before.
