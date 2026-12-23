# Imported enum fields in synchronous records

The default GSX record profile accepts a field whose type is an imported,
fieldless Goose enum:

```gsx
import messages from "./messages";

struct Profile {
    locale: messages::Locale,
    visits: i64,
}
```

The enum remains nominal. A field declared as `messages::Locale` cannot be
initialized or assigned from another enum type, even when the members have the
same names. Generated state validation checks the complete membership set, and
the resume decoder rejects an image containing an invalid enum tag before it
can become active. Whole-record staged assignments preserve the same check on
commit, and the generated browser client uses the same model and validation as
native SSR.

This is intentionally a synchronous, fieldless-enum slice. Foreign imported
enum-record adapters now have a separate bounded standalone `--async` mapping
slice; this document's native/default proof does not cover that adapter path.
Foreign imported enum-record adapters remain gated in `--async-view`, actions,
collections and public record codecs. Authored records use a separate qualified
private async-view enum-cell path, described in [async-values.md](async-values.md).
This default-profile proof does not qualify that path. See
[foreign-enum-records.md](foreign-enum-records.md) for the standalone adapter's
separate native/Wasm qualification. Top-level public enum scalar RPC values
retain their existing codec; this is not a blanket enum RPC restriction.

The source-backed regression is `examples/server_enums/RecordProfile.gsx` and
`tests/record_imported_enum.py`; the latter also executes the generated Wasm
client through `tests/record_imported_enum.mjs`.

## Ordinary Goose record helpers

The default bridge also discovers a previously declared enum used inside an
imported Goose struct, such as `enum Mode { cold, warm }` followed by
`struct Profile { mode: Mode, count: i64 }`. Both the helper's argument and
result retain that same nominal `Mode` type. Existing record adapters pass the
typed field directly; no ordinal cast or new state representation is needed.
This paragraph's proof is default synchronous only. The separate foreign
adapter also admits the same nominal field in standalone `--async`, while
`--async-view`, actions, collections and rich codecs retain their gates; see
[foreign-enum-records.md](foreign-enum-records.md).

The authored source pair is
[`EnumRecord.gsx`](../../examples/async_imports/EnumRecord.gsx) and
[`enum_record_helpers.goose`](../../examples/async_imports/enum_record_helpers.goose).
The focused regression is `tests/imported_enum_record.py`.
