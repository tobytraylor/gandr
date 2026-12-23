# B051 bounded task admission evidence

This focused proof covers the currently supported B003 task API, not dynamic
wait-graph cycle detection or universal deadlock freedom. A 31-level chain of
valid joins settles after its leaf resolves, and a reverse-slot variant fills
all 32 task slots, releases them in descending order, then builds the pending
chain into those forced slots. This exercises the 32-node scope bound and its
worst slot order without inventing a self-reference. A 33rd task admission
returns the structured `CAPACITY` error without corrupting existing work;
disposal replaces queued work with `CANCEL_SCOPE`. Stale generations and
foreign-owner tokens are rejected while an unrelated scope still resolves.

The same Goose source runs natively and in generated Wasm:

```text
python3 tests/task_admission_bounds.py
```

The runtime API only joins already-created tokens, so supported construction is
acyclic by construction. External work that never resolves remains an opaque
host-liveness problem; this proof does not classify such a wait as a cycle.
