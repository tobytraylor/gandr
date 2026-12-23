# GANDR-M008: duplicate imported field or enum member

M008 means that a declared imported record contains the same field name more
than once, or that an imported fieldless enum repeats a member name. Every
field and member must be unique within its declaration so generated access and
nominal metadata remain unambiguous.

## Imported record fields

Remove the repeated field or rename one of the fields, then update its uses.
Do not reorder unrelated fields as a repair: record field order is part of the
declared shape and generated codecs use that order.

```goose {"mode":"skip","reason":"requires the imported helper module to be compiled through the module loader"}
namespace helpers;
struct Profile {
    count: i64,
    count: i64,
}
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper module to be compiled through the module loader"}
namespace helpers;
struct Profile {
    count: i64,
    total: i64,
}
```

## Imported enum members

Remove the duplicate member or rename it. Enum members are ordinal values, so
do not reorder existing members to make a duplicate appear distinct: changing
their order changes the existing enum ABI and can invalidate serialized state.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper module to be compiled through the module loader"}
namespace modes;
enum Mode { cold, warm, cold }
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper module to be compiled through the module loader"}
namespace modes;
enum Mode { cold, warm, hot }
```

## Imported function parameters

Imported Goose helper parameters also need distinct names. Remove or rename the
repeated parameter; do not discard a name with `_`, and do not treat duplicate
parameters as function overloading. Parameter order and declared types remain
part of the helper signature.

Bad:

```goose {"mode":"skip","reason":"requires the imported helper module and compiler profile setup"}
namespace helpers;
fn choose(value: i64, value: bool) -> i64 { return 0; }
fn other(_: i64, _: i64) -> i64 { return 0; }
```

Correct:

```goose {"mode":"skip","reason":"requires the imported helper module and compiler profile setup"}
namespace helpers;
fn choose(zebra: i64, alpha: bool) -> i64 {
    if alpha { return zebra + 7; }
    return zebra;
}
```

Use the canonical declared order and names at every call boundary. This guide
does not add parameter destructuring, overload resolution, or a discard-name
exception.

M008 is local to one record or enum declaration. It does not change global enum
type limits, capacities, import aliases, or nominal-type identity, and it does
not introduce overloads or a second declaration syntax. Keep the declaration
in its defining module and use one canonical name at each qualified type
boundary.
