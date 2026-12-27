# Use signals and effects

Use the canonical signal syntax:

```text
signal count = 0;
signal doubled = count * 2;
signal local = untrack(prop);
```

Tracked reads make a read-only derivation. `untrack` reads without adding a
tracked dependency, so use it when an independent seed is intended. Ordinary reads observe committed
state. Scalar writes are staged during an event and committed atomically with
the derived values before the DOM and effects are published.

Optional annotations check existing types without changing reactivity:
`signal label: string = "ready"` and `let initial: i64 = untrack(count)`.
Ordinary component lets remain immutable snapshots; tracked initializers still
require `signal`. Scalar, bounded-string, declared/imported nominal-record and nominal-enum
annotations preserve their profile limits; they do not insert conversions. An
imported record annotation such as `helpers::Profile` uses that exact declared
type, not another record with similar fields.

Use `flush()` when an event must publish its queued writes immediately. Use
`latest(...)` only where the profile permits a preview of newer unflushed
writes; a preview is not a publication. Effects use the trailing-block form:

```text
effect(doubled) { value => print(value); }
```

The source-backed effect example is inserted by the guide generator:

<!-- example: doc-effects -->

Keep effects for observable work after coherent publication. Do not use an
effect to repair a write ordering problem or to emulate a resource API. When
the compiler reports a reactive scheduling code, follow the diagnostic card
and preserve the documented source/derived boundary.

Read the [reactive scheduling design](../design/reactive-scheduling.md) and
[signal profile](../design/async-signals.md) for async refresh, cancellation,
stale generations, and the current restrictions.
