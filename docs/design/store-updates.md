# Store updates: first bounded slice

This document describes the first B013 experiment. It adds one owner-controlled
operation for a writable flat record signal:

```gsx
update(profile) { draft =>
    draft.age += 1;
    draft.active = true;
}
```

The compiler seeds `draft` from the source's latest queued value (or its
committed value when no write is queued). The block is synchronous and scoped:
the draft cannot escape, suspend, flush, update another source, or nest another
`update`. Completion stages one replacement record for the ordinary flush
boundary. Other readers continue to observe committed state until that flush.

The current bounded implementation supports declared records with nested
string, boolean and integer leaves, field assignment, `+=`, `-=`, `++` and
`--`. Expressions on the right side are checked by the normal GSX type checker
and can read the draft and committed bindings. Nested leaf paths remain
synchronous and owner-scoped; they do not add dynamic property subscriptions.
Bounded indexed nested record paths such as `draft[selected].address.city` are
supported in this synchronous profile with the same transactional draft and
committed-read rules as flat collection fields. The update is still one
whole-list commit, not a fine-grained field subscription. See the
[`NestedCollectionDraft.gsx`](../../examples/records/NestedCollectionDraft.gsx)
source example and `python3 tests/nested_collection_draft.py` native/Wasm
proof. Nested indexed lists, async/general draft recovery, general collection
stores, typed recovery or arbitrary helper mutation remain unsupported.

List drafts also support the standard Goose structural operations
`draft.push(record)` and `remove_at(draft, index)`. They operate on the existing
bounded list capacity, validate the index/capacity before publication and remain
part of the same transactional commit. `insert_at(draft, index, record)` is also
available for bounded lists: it shifts existing rows at the requested position
and validates index/capacity before publication. Dynamic collection resizing
remains unsupported. See
[`CollectionStructure.gsx`](../../examples/reactivity/CollectionStructure.gsx)
and [`CollectionInsertDraft.gsx`](../../examples/reactivity/CollectionInsertDraft.gsx)
with `python3 tests/collection_insert_draft.py` for the keyed insertion proof.
`draft.clear()` is the corresponding bounded operation for removing every row;
it commits an empty list, retires existing keyed generations, and allows later
repopulation to create fresh row-local state. See
[`CollectionClearDraft.gsx`](../../examples/reactivity/CollectionClearDraft.gsx)
and `python3 tests/collection_clear_draft.py`.

When a list is used by the bounded keyed `For` profile, structural commits are
reconciled by key: existing row-local state follows its key, a new key receives
fresh state, and events carrying a retired row generation are rejected. The
source-backed [`CollectionKeyedDraft.gsx`](../../examples/reactivity/CollectionKeyedDraft.gsx)
proof exercises this in native and Wasm. This remains the bounded keyed slice,
not general dynamic collection ownership or arbitrary nested lists.

Only assignments to the named draft parameter are accepted. The parameter is a
lexical alias to compiler-owned temporary storage; its spelling cannot shadow
generated state/write variables. Empty blocks, other-source writes, nested
updates, suspension, nonlocal returns and escaping helper calls are rejected.
`latest(...)` inside a draft and draft updates in the separate async-view
profile are explicitly unsupported.

`python3 tests/store_updates.py` checks accepted and rejected authoring cases
and native staging. `node tests/store_updates_runtime.mjs` compares exact native
and Wasm state bytes, queued dispatches, committed versus draft reads, no-op
updates, effect/DOM publication and disposal. The live source-backed example is
`/examples/stores`, using `examples/reactivity/StoreUpdate.gsx`.

The separate `--collections` profile already has a bounded collection draft
implementation. This default profile is intentionally smaller and does not
claim general Solid store compatibility.

Nested records are exercised by the source-backed
`examples/records/NestedDraft.gsx` example. The implementation reuses the
existing record compiler/runtime representation and queued/committed update
contract; it does not introduce a second store or migrate to a community
record library.

## Read-only selected records

The bounded selected-record step reuses the same owned record representation
for `signal selectedUser = users[selectedIndex]`. It is a read-only projection:
the list remains the mutation owner, and invalidation conservatively tracks the
whole list plus the selected index. The proof covers nested fields, reorder,
replacement and an indexed `update(users)` draft; it does not add a writable
projection API or a general store graph. See
[`selected-record projection`](selected-record-projection.md) and
[`SelectedRecordProjection.gsx`](../../examples/records/SelectedRecordProjection.gsx).
