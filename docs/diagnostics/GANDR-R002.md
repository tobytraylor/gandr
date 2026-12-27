# GANDR-R002: tracked values use `signal`

Use `signal` for a derived reactive value. Use `untrack(...)` only when an
intentional independent snapshot is wanted.

The diagnostic points at the beginning of the tracked initializer expression,
including a multiline initializer or one in an included component. Replace
`let` with `signal` when the value should keep tracking its inputs. For an
intentional independent seed, use `let snapshot = untrack(count)` instead.

Bad:

```gsx {"id":"diagnostic-r002-bad","mode":"reject","diagnostic":"GANDR-R002"}
fn App() {
    signal count = 0;
    let doubled = count * 2;
    return (<p>{doubled}</p>);
}
```

Correct:

```gsx {"id":"diagnostic-r002-correct","mode":"compile"}
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return (<p>{doubled}</p>);
}
```
