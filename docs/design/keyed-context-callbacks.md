# Inherited callback context in keyed rows

The bounded keyed renderer allows a component inside a keyed row to resolve a
typed callback with the existing `from` syntax:

```gsx
fn Inherited() from (onChange: fn(i64)) {
    return <button onClick={() => onChange(1)}>Inherited</button>;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    return <li><button onClick={() => clicks++}>Local {clicks}</button><Inherited /></li>;
}
```

Resolution walks rendered output ancestry and selects the nearest public
callback prop with the requested name and signature. It does not search local
callback declarations or the caller's lexical scope. Consequently the parent
callback remains the authority for `Inherited`, while `clicks` remains owned by
the row and follows its keyed identity across reorder. Events from a retired
row generation are rejected.

A row-owned callback can also be exposed through a nested provider component:

```gsx
fn LocalInherited() from (onLocal: fn(i64)) {
    return <button onClick={() => onLocal(1)}>Inherited local</button>;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    fn rowLocal(value: i64) { clicks += value; }
    return <LocalProvider onLocal={rowLocal}><LocalInherited /></LocalProvider>;
}
```

Here the callback still cannot escape the row: the descendant event updates the
row's `clicks`, and an old event is rejected after that row is removed.

This is a bounded synchronous composition slice. It does not add refs,
escaping function values, async callbacks, dynamic component mounting or
general context registries. Missing or mismatched callback context remains a
compile-time error.
