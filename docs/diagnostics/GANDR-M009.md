# GANDR-M009: unsupported imported record field

M009 means that an imported Goose record uses a field type outside the bounded
record bridge. Supported fields are `i64`, `bool`, a supported fieldless enum,
a previously declared supported record, or bounded text with a literal
`u8[..N]` capacity from 1 through 256. This is a Gandr imported-helper
contract; it is not a change to Goose's general array grammar and does not ban
other valid Goose array forms.

Use a bounded live-length field rather than a fixed-capacity array. The bytes
are owned by the adapter for the call, checked as UTF-8, and never silently
truncated. Capacity is measured in UTF-8 bytes, not Unicode code points.

Bad:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Profile { label: u8[16], count: i64 }
fn describe(value: Profile) -> i64 { return value.count; }
```

Correct:

```goose {"mode":"skip","reason":"requires the imported-record helper context supplied by the focused diagnostic fixture"}
namespace helpers;

struct Profile { label: u8[..16], count: i64 }
fn describe(value: Profile) -> i64 { return value.count; }
```

The same diagnostic applies to a nonliteral, zero, or out-of-range capacity.
Choose a literal from `1` through `256`; for example, `u8[..16]` owns at most
16 UTF-8 bytes for the imported call. A multibyte string can therefore exceed
the capacity even when its character count appears to fit. For arguments, the adapter rejects an oversized value before invoking the
helper. Returned text is checked while copying the helper result. Neither
path shortens the value or publishes a borrowed slice.

M009 also covers unsupported field kinds such as an unbounded slice, fixed
array, or another type outside that admitted set. This guide describes the
bounded Gandr bridge only. It does not claim that those forms are invalid
Goose, that all Goose records have these limits, or that arbitrary text/array
values are supported by async, action, collection or RPC profiles.
