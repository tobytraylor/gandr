# GANDR-M012: duplicate imported type or generated record name

M012 means that one qualified enum or record name was declared more than once,
or that an imported record's generated model name collides with an authored
record. Gandr keeps imported type identity nominal: one qualified declaration
must have one definition, and the generated record name must remain unique.

## Duplicate qualified declarations

Remove the duplicate declaration or give it a different qualified name in the
defining module. Changing only the import alias is not a repair: aliases are
package identity, not a way to create two definitions for the same qualified
enum or record.

Bad (`helpers.goose` contains both declarations):

```goose {"mode":"skip","reason":"requires a two-declaration helper module; tests exercise the complete module layout"}
namespace helpers;
struct Profile { count: i64 }
struct Profile { label: u8[..16] }
```

Correct:

```goose {"mode":"skip","reason":"requires the helper module to be compiled as an imported package"}
namespace helpers;
struct Profile { count: i64, label: u8[..16] }
```

The same rule applies to fieldless enums. Keep one declaration for
`helpers::Mode`; if two concepts need distinct nominal types, declare distinct
names such as `Mode` and `DisplayMode` and update their uses accordingly.

## Imported record versus authored record collision

Imported records receive compiler-generated model names such as
`ImportedRecord_1`. Leave the `ImportedRecord_` prefix unused in authored types;
if a collision is reported, rename the authored record to an application name
such as `LocalProfile` and update its uses. Imported and authored records may
share a short name because module qualification preserves their distinct
types.

```gsx {"mode":"skip","reason":"requires the helpers.goose module shown above"}
import helpers from "./helpers";
struct LocalProfile { count: i64 }
fn App() {
    let value = helpers::Profile { count: 1, label: "ready" };
    return <p>{value.count}</p>;
}
```

M012 concerns type declarations and generated names only. It is not a function
overload policy: functions may not be made valid by duplicating a type, and
this diagnostic does not add overload resolution or a second import syntax.
Use one canonical declaration and keep the nominal type visible at its
defining module.
