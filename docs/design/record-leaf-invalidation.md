# Bounded record-leaf invalidation

The synchronous default compiler can avoid republishing unrelated direct DOM
bindings that read scalar members of a record signal. Existing expressions such
as `profile.name` and `profile.age` are unchanged; this is a compiler/runtime
optimization, not a new store or reference API.

Record source commits still compare and publish the complete record, preserving
whole-record effects, memo behavior, keyed reconciliation and resumable state.
The transient `Writes.leaf_dirty` mask is computed before a committed record is
replaced and is consumed by the browser publication pass. It is not serialized
in `State` and does not alter the resumption ABI.

Direct scalar members and supported nested scalar paths receive bounded tokens.
Composite values, opaque helpers, async-view paths and token-space overflow
conservatively use whole-record invalidation. A synchronous scalar composition
such as `profile.age + offset` retains the `profile.age` leaf mask while also
recording `offset` as an unfiltered source: name-only record commits skip that
binding, while age or offset changes publish it. This is not general Solid-style
store field tracking.

`untrack(...)` is a hard dependency boundary for this metadata as well: the
compiler clears ordinary dependencies, leaf masks, source classifications and
root/path provenance together. The focused `UntrackLeafTracking.gsx` proof
covers direct and nested untracked reads, a tracked leaf plus an untracked
operand, fully tracked scalar composition, and `string.len` leaf publication.

`examples/reactivity/LeafTracking.gsx` and `tests/leaf_tracking.py` exercise
age-only, name-only, mixed scalar/record and conditional updates with native
state and generated-client Wasm host-write observations. The existing
`scripts/build-record-effect.py` regression verifies whole-record effects still
run and suppress semantically equal records.


Nested terminal paths share a per-compilation root-type/path registry; composite
prefixes consume no token. See [nested record publication](nested-record-leaf-invalidation.md).
`tests/nested_leaf_resident.py` verifies actual resident A/B/A requests with
prefix-cache hits and standalone byte parity. Native/Wasm overflow tests cover
bit63 and the conservative token64 fallback.
