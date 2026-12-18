# Typed component callbacks (B011)

The first callback slice gives a child a typed operation owned by its parent.
The child receives a read-only prop and may invoke the callback from a normal
synchronous event. The parent callback remains the authority that stages a
source update.

```gsx
struct User { id: i64, age: i64 }

fn UserRow<onBirthday: fn(i64)>(user: User) {
    return (
        <button onClick={() => onBirthday(user.id)}>Birthday</button>
    );
}

fn App() {
    signal count = 0;
    signal user = User { id: 7, age: 32 };
    fn birthday(id: i64) { count += id; }
    return (<UserRow user={user} onBirthday={birthday} />);
}
```

The bounded synchronous profile also supports boolean value props and boolean
typed callbacks. The callback signature remains in the generic component
parameter list, rather than becoming an ordinary value parameter:

```gsx
fn Toggle<onChange: fn(bool)>(active: bool) {
    return (<input type="checkbox" checked={active}
        onChange={(event) => onChange(event.currentTarget.checked)} />);
}

fn App() {
    signal active = false;
    fn setActive(value: bool) { active = value; }
    return (<Toggle active={active} onChange={setActive} />);
}
```

This is a bounded compiler-specialized form, not an escaping Goose closure or
a general function-value ABI. The current profile supports `fn()`, `fn(i64)`,
`fn(bool)`, bounded owned UTF-8 `fn(string)`, `fn(Profile)` for a declared
record with bounded nested string/boolean/integer leaves, and
`fn(messages::Locale)` for an imported enum,
synchronous bodies containing signal assignments, and static component
specialization. Callback invocation keeps the child event's owner lifetime
checks and the parent's update authority; disposed events cannot publish.

String callback arguments are validated UTF-8 values copied into the owned
bounded-text staging representation. Literal and live child arguments use the
same path; this is not an escaping closure or a general string ABI.

Boolean props are read-only in the child, and checkbox payloads use the existing
B012 typed event path; no new function-value or browser runtime ABI is added.
Declaration and supplied callback signatures must match exactly, including
the exact scalar, flat-record or imported-enum identity. Similar record fields
or a different enum do not make signatures interchangeable.

The callback does not make `user` writable. A child can read its live record
prop, while only the parent-owned `count` source may be staged by `birthday`.
Static callback forwarding through another typed component is supported. This
first slice rejects callback props inside keyed `For` rows until parent/row
owner identity is covered by a dedicated generation test.
Declare an owner handler after the signals it captures; forward local captures
are rejected. Multiple static parent instances retain separate captured state.
Callbacks cannot suspend, return a value, capture an escaping mutable local,
recurse, or outlive their owner. Async callbacks, optional/dynamic
callbacks, callback errors, and dynamic callback selection remain future work.

## Records and imported enums

[RecordCallback.gsx](../../examples/components/RecordCallback.gsx) copies one
owned flat record through a child callback into its parent signal.
[NestedRecordCallback.gsx](../../examples/components/NestedRecordCallback.gsx)
extends that same exact nominal callback to a declared nested record. The
child sends an owned value snapshot; the parent remains authoritative for
staging and publication. Bounded text retains the same owned representation.
[EnumCallback.gsx](../../examples/components/EnumCallback.gsx) uses the actual
generated-message enum for both `fn(messages::Locale)` and the parent handler.
No integer conversion or alternate authoring syntax is introduced. The canonical
application browser harness verifies both examples in Chromium and Firefox;
matching version2 receipts are published only after native/Wasm and real-control
checks pass.
