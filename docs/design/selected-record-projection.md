# Read-only selected-record projection

The bounded B013 slice supports an existing-syntax, read-only projection from
a record list:

```gsx
signal selectedIndex = 0;
signal selectedUser = users[selectedIndex];
```

The selected value is an owned record value, not a stable-key lens or writable
alias. The proof covers valid indices `0` and `1`, nested `city` and `active`
fields, selection changes, list reorder, an owner-controlled indexed draft
update, and list replacement. Invalidation conservatively includes the whole
list and selected index; it does not claim a general dependency graph.

The source-backed proof is
[`SelectedRecordProjection.gsx`](../../examples/records/SelectedRecordProjection.gsx),
with `python3 tests/selected_record_projection.py`. It writes actual native
`State[1]` frames, validates every checkpoint, restores the unmodified
generated client from that frame, and exercises the same trace in Wasm. The
trace is Denver/false → Austin/true → Denver/false → Boulder/false →
Boulder/false, including disposal and late-event rejection.

Write authority remains with `users`. Assigning to `selectedUser` and calling
`update(selectedUser)` are rejected. A direct member assignment through the
selected expression is rejected by the existing `focus()`-only reference
grammar; this is a syntax guard, not a general field-write authority rule. No
`untrack` seed, stable-key reattachment, mutable alias, invalid-index recovery,
dynamic graph, or browser-engine conformance is claimed.

Implementation reuses existing index lowering, owned record representation and
conservative invalidation. Awesome Goose and Goose Index were reviewed; no
compatible projection/ownership library was adopted.
