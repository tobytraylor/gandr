# GANDR-M011: imported record is too wide

M011 means that an imported record declares more than eight direct fields for
the bounded Gandr record bridge. This is a bridge metadata bound, not a Goose
structural limit and not a universal ban on records with many values. Preserve
the information: do not silently drop fields or truncate a record.

Bad:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Wide {
    a: i64, b: i64, c: i64, d: i64, e: i64,
    f: i64, g: i64, h: i64, i: i64
}
fn score(value: Wide) -> i64 { return value.a + value.i; }
```

Correct for the default synchronous bridge:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Left { a: i64, b: i64, c: i64, d: i64, e: i64 }
struct Right { f: i64, g: i64, h: i64, i: i64 }
struct Wide { left: Left, right: Right }
fn score(value: Wide) -> i64 { return value.left.a + value.right.i; }
```

The corrected shape has nine expanded leaves but only two nested record
members at the root. The default synchronous bridge applies its existing
expanded-leaf and depth checks, including the 32-expanded-leaf bound. The
standalone async imported-function profile retains its two-level,
eight-expanded-leaf bound. Nesting is therefore a
structured repair for the default bridge, not a way to bypass every profile's
limits.

Choose meaningful nested records or split the operation into semantically
separate values. Do not claim that M011 changes Goose's general record grammar,
adds a variadic record representation, or expands async, action, collection or
RPC codecs.
