# GANDR-M026: record shape is outside the selected profile

M026 is emitted when a record field shape is valid Goose but is not admitted
by the selected Gandr profile. The diagnostic is intentionally profile
specific; it is not a ban on the record, enum, or nested record declaration.

## Imported enum fields

An imported record containing a fieldless imported enum is supported in the
default synchronous profile, standalone `--async`, and the bounded private
static `--async-view` extension (focused native/Wasm owner and client proof qualified). Keep the helper
module and its nominal declarations together:

```goose
namespace modes;
enum Mode { cold, warm }
struct Profile { mode: Mode, label: u8[..16], count: i64 }
```

```gsx
import modes from "./modes";
extern async fn fetchNumber(id: i64) -> i64;
async fn App(id: i64) -> modes::Profile {
    let value = await fetchNumber(id);
    return modes::Profile { mode: modes::Mode.warm, label: "ready", count: value };
}
```

Actions and collections remain outside this shape; use scalar fields or a
supported flat record shape there. The standalone proof is
`examples/async_imports/ForeignEnumRecords.gsx` and
`tests/async_foreign_enum_records.py`.

```gsx {"mode":"skip","reason":"requires the private async-view invocation and helper module; tests/async_foreign_enum_view.py supplies the complete qualified context"}
import modes from "./modes";
fn App() { signal value = modes::Profile { mode: modes::Mode.cold, label: "x", count: 1 }; return <p>{value.count}</p>; }
```

## Nested imported records

Nested imported records are admitted by the default and standalone async
profiles, and by async-view where the nested shape is otherwise supported.
Actions and collections currently require the record to be flattened. If M026
points at a nested field, use a flat record for that profile; do not change the
nominal type to a same-shaped substitute.

```goose
namespace records;
struct Inner { count: i64, label: u8[..16] }
struct Outer { inner: Inner, active: bool }
```

The restriction is checked while importing the helper fields, so the source
location identifies the field type that crosses the profile boundary. It does
not imply a general RPC codec, collection, or async-view dynamic-record API.

## Public server-function signatures

Top-level enum arguments and results are admitted by the server-function
codec. A public server function whose parameter or result is a record
containing an enum remains outside the flat RPC signature slice, even when the
record is otherwise bounded:

```gsx {"mode":"skip","reason":"requires the server-functions profile and generated support files; tests/server_enum_record_signature_rejection.py supplies the complete fixture"}
server async fn getProfile(profile: Profile) -> i64 {
    return profile.count;
}
```

Flatten the enum into the endpoint's scalar signature, or keep the enum-bearing
record inside a private server helper and expose an admitted scalar/enum
boundary. This gate does not reject a top-level `Mode` argument or result.
