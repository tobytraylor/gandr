# Nested async record codec evidence

The focused `tests/nested_async_codec.py` proof compiles the source-backed
`examples/async_records/NestedFunctions.gsx` model, then calls its generated
`decode_record_*`, `encode_record_*`, and `valid_record_*` functions directly.
The native and actual Wasm runs round-trip a schema-ordered nested record with
the owned UTF-8 label `nested 🪿`.  The proof also checks record type/count
validation and rejects a truncated packet.

The generated record helpers are deliberately low-level.  They consume fields
in declaration order; the wire format has no independent member-name tags.
`decode_payload` is the transactional boundary emitted for an external
record-result response and restores the payload object/text counters when that
decode fails.  The current `NestedFunctions` source has only an `i64` external
capability, so its generated model has no record-result `decode_payload` branch.
Consequently this focused direct-helper proof does not claim rollback or
no-allocation-on-failure for `decode_record_*` itself: a truncation after the
child text is allocated leaves those low-level allocations in the `Store`.
Adding a typed nested external response solely to reach the transactional
branch would widen the authoring/profile scope and is intentionally deferred.
