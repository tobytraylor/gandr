# Local async record arguments

The async compiler now accepts declared flat records as parameters to local
defined async functions. Records may contain `i64`, `bool`, and bounded UTF-8
`string` fields. The call syntax is ordinary Goose/GSX; no new argument form is
introduced.

At an async boundary the compiler copies the record into the owner payload
store and passes a checked handle. Nested local async calls reuse the same
payload store. The generated runtime validates the record type, field count,
owned string handles, and canonical boolean cells before starting work. The
source-backed example forwards the record through a local async call and then
suspends on an external scalar `fetchNumber` request, demonstrating that the
record remains available across the suspension. Raw pointers and borrowed
record fields do not cross it.

The original proof below covers local frames. Current server/RPC flat-record
arguments use the separate [versioned request codec](server-functions.md);
external capability adapters retain their existing scalar contract. Malformed
and wrong-shape handles fail before member access. General collection and
variant parameters remain unsupported; see [the current value contract](async-values.md)
for bounded nested records and mutable fields. Parameter counts use
signature-derived storage and the existing function-value/frame/request bounds,
rather than a separate four-parameter rule.

The focused proof is `python3 scripts/build-async-record-args.py`. It compiles
and executes the same conformance source natively and in Wasm, and checks the
explicit server-record diagnostic with `tests/async_record_arguments.py`.
