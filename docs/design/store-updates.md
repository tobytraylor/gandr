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
Indexed nested list paths, async/general draft recovery, general collection
stores, typed recovery or arbitrary helper mutation remain unsupported.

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
