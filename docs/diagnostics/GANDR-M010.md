# GANDR-M010: empty imported record

M010 means that an imported Goose struct has no fields. Gandr's current
imported-record bridge admits nonempty structs, so this declaration is
rejected during module scanning. This is a profile limitation, not a Goose
language restriction.

Remove the empty declaration from the imported package closure or give the
record a meaningful supported field. This applies even when no GSX expression
currently constructs the empty record: the imported package scanner must be
able to represent every imported struct it admits. For example, an integer
field is sufficient:

Bad:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Marker {}
fn describe(value: Marker) -> i64 { return 0; }
```

Correct:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Marker { present: i64 }
fn describe(value: Marker) -> i64 {
    return value.present;
}
```

The supported field set remains bounded: integer and boolean fields, fieldless
enums where the selected profile has an ordinal representation, previously
declared supported records, and bounded UTF-8 fields such as `u8[..16]`.
An empty record may still be useful in ordinary Goose code, but it cannot remain
in a package closure selected for Gandr imported-record analysis. Move it to a
separate non-imported package when that is the intended meaning.

This is a bridge-shape diagnostic, not a native Goose validity claim and not a
new universal type restriction. The diagnostic points to the record name so
the author can either add a meaningful field or keep the record in ordinary
Goose code outside Gandr's imported-record materialization profiles.
