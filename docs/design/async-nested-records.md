# B009 bounded nested async results

The standalone --async profile now accepts an existing declared record as one
field of another declared record result. This is a recursive extension of the
existing record syntax, not a new authoring form:

    struct Inner { count: i64, label: string }
    struct Outer { inner: Inner, active: bool }
    async fn App(id: i64) -> Outer {
        return Outer {
            inner: Inner { count: id, label: "nested" },
            active: id > 0,
        };
    }

The initial contract is intentionally bounded. The result tree has at most two
record levels (the result and one child-record level) and at most eight scalar
leaves. Leaves may be i64, bool, or bounded owned string; collections,
optional/variant values, references, and nested server/action codecs remain
rejected. The async-view bridge converts the nested payload into its declared
GSX State record and preserves owned text. Existing flat records retain their
format and behavior.

The generated payload store keeps a handle for each child object, recursively
validates those handles, and copies strings into the existing owned text arena.
The result stream keeps the existing GSX1 header and schema-ordered fields;
nested fields are consumed recursively using the declared record identities
instead of flattening the public type. JSON rendering follows the same shape.
There is no general nested-record parameter claim in this increment. The
async-view bridge has native-to-Wasm image-resume evidence for this bounded
shape, including a subsequent event refresh with owned UTF-8 text.

Focused evidence:

    python3 tests/nested_async_records.py
    node tests/nested_async_records.mjs
    python3 tests/record_functions.py
    python3 tests/nested_async_view.py


## Reuse review

Reviewed Awesome Goose and Goose Index during this increment. The searchable
Index endpoint was unavailable, so no complete new Index compatibility audit is
claimed. The listed goose-json package uses a native C++17 adapter and exposes
serialize/deserialize APIs; its documented unsupported enum/array cases and
native build dependency do not supply the shared browser-Wasm task-payload ABI.
Retain the existing async_values object/owned-text store and pinned goose-text
validation for this compiler extension. This does not authorize migrating or
replacing ordinary application JSON libraries.

Sources: https://github.com/carabistouflette/awesome-goose,
https://github.com/safdafang/goose-index,
https://github.com/carabistouflette/goose-json.
