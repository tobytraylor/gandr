# Typed callbacks in keyed rows

The bounded keyed-record renderer now accepts an existing typed callback prop
inside a keyed row. A callback may be passed through a row component to another
component, while the callback's writable signal remains owned by the component
that declared it:

```gsx
fn Forward<onChange: fn(i64)>() {
    return <button onClick={() => onChange(1)}>Forward</button>;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    return <Forward onChange={onChange} />;
}
```

Keyed reconciliation still controls the callback event's row slot and
generation. Reordering retains a row's local signal, and an event carrying a
retired generation is rejected. This increment does not add escaping function
values or async callbacks. Inherited void callbacks inside keyed rows are
qualified separately in [keyed callback context](keyed-context-callbacks.md);
returning callback context inside keyed rows remains unsupported.

The source-backed proof is `examples/reactivity/KeyedCallbacks.gsx`, exercised
by `tests/keyed_callbacks.py` and its generated-client Wasm companion.
