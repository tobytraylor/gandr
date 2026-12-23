# Nested record leaf invalidation

The bounded synchronous record-leaf optimization also recognizes direct scalar
paths through declared records, such as `profile.home.city`. The compiler keeps
the signal's root and the complete member path while lowering the expression;
the commit pass compares old and new leaf values before replacing the record.
The browser publication pass uses that mask after the coherent commit. Unrelated bindings, including a sibling such as
`profile.office.city`, are not republished.

Nested paths use the same transient `Writes.leaf_dirty` mask as direct fields.
The path registry is reset for each compilation request, keyed by root record
type and full path, and is looked up during emission rather than allocating
tokens for unread fields. The mask is not serialized and the resumption ABI is
unchanged. Repeated record types under different roots therefore get distinct
tokens and deterministic output independent of route order or cache hits.

There are at most 64 path tokens per compilation. A path beyond that budget is
given token zero and uses the conservative binding check; bit 63 is emitted as
an unsigned `u64` mask and is not converted through signed `i64`. Opaque
expressions, async views, effects, memos, keyed rows and general stores retain
their existing conservative behavior. Synchronous scalar compositions may
retain nested leaf masks alongside unfiltered scalar source bits, preserving
the nested sibling skip while still publishing for the unfiltered operand.
This is a bounded publication optimization, not general fine-grained store
tracking.

`examples/reactivity/NestedLeafTracking.gsx` and
`tests/nested_leaf_tracking.py` cover sibling nested i64/bool paths and actual
generated Wasm host writes. `tests/nested_leaf_overflow.py` covers the bit-63
boundary and the conservative bit-64 fallback in native and generated Wasm.

`tests/nested_leaf_resident.py` additionally verifies actual resident A/B/A
requests with parsed-prefix reuse and exact standalone output parity.
