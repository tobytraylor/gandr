# Imported-enum returning projections

The default synchronous profile permits a pure, non-escaping returning
component callback whose parameter is a nominal fieldless enum imported from a
Goose module and whose result is an existing scalar (`i64`, `bool`, or
`string`). For example, `fn(Locale) -> i64` is specialized at the call site;
it is not a runtime function value or a new callback ABI.

The callback argument retains its imported enum identity. A handler accepting a
different imported enum with the same members is rejected. The one-return
expression may capture ordinary parent signals, and those dependencies remain
owned by the parent. The existing restrictions remain: one return expression,
no helper/resource calls, no escaping callback, and no async-view, actions, or
collection profile support.

`examples/components/ReturningEnumProjection.gsx` and
`tests/returning_enum_projection.py` / `.mjs` provide native and executed-Wasm
evidence, including resumed `State[1]`, zero initial resume writes, enum and
captured-scalar updates, equal-assignment suppression, and disposal.
