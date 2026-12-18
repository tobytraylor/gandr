# GANDR-R002: tracked values use `signal`

Use `signal` for a derived reactive value. Use `untrack(...)` only when an
intentional independent snapshot is wanted.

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
