---
title: "Components and GSX / Gandr"
description: "Write renderer structure with functions, typed props and familiar markup."
eyebrow: "CONCEPTS"
---

# Components and GSX

Write renderer structure with functions, typed props and familiar markup.

## Functions and structure
A component is authored as a function returning GSX structure. Lowercase tags are intrinsic HTML elements; uppercase names refer to component definitions supplied to the compiler. The compiler supports static components, bounded keyed children and dedicated async component profiles with explicit ownership.

## Props and events
Scalar components support typed integer and boolean props. Live derived props follow the parent value. Event code stages source writes instead of mutating committed state immediately. The [props example](../../../examples/reactivity/examples/ReactiveProps.gsx) shows the actual supported syntax.

## A counter across component boundaries

The same `x` and `x * 2` counter works when its parts live in separate
components. `App` owns `x`; `CounterView` forwards its live value to `Doubled`,
which derives `x * 2`. The button sends an increment request through the
forwarded callback to `App`.

<!-- gandr:example {"ref":"ExampleReactiveCounterPlayer"} -->

**`examples/components/ReactiveCounter.gsx`**

```gsx
// One owner, live values flowing down, and an increment request flowing back up.
fn App() {
    signal x = 0;
    fn increment() { x++; }
    return
    <CounterView x={x} onIncrement={increment} />
    ;
}

// Forwarding a prop preserves its connection to the parent's signal.
fn CounterView<onIncrement: fn()>(x: i64) {
    return (
        <section>
            <p>x = {x}</p>
            <Doubled x={x} />
            <IncrementButton onIncrement={onIncrement} />
        </section>
    );
}

// This derivation updates whenever the live x prop changes.
fn Doubled(x: i64) {
    signal doubled = x * 2;
    return
    <p>x * 2 = {doubled}</p>
    ;
}

// The child requests a change; App still owns and updates x.
fn IncrementButton<onIncrement: fn()>() {
    return
    <button onClick={() => onIncrement()}>Increment</button>
    ;
}
```
<!-- /gandr:example -->

Click **Increment**: `0 / 0` becomes `1 / 2`, then `2 / 4`.
Passing `x={x}` keeps the prop live across each component call; no manual
subscription or copied local state is needed. Props are read-only. The
`onIncrement` callback preserves the original owner's authority to update `x`.
This example uses synchronous values; it does not cross async loading or error
boundaries. [Open the example](/learn/examples/reactive-counter).

## Composition today
Static composition is supported. The keyed For slice retains child-local state and DOM across moves. Ordinary components support named children slots, optional empty slots and forwarding; [Children and slots](children.md) demonstrates live caller bindings and retained child state. Markdown templates retain their static layout contract. [Typed inherited requirements](context.md) resolve the nearest rendered ancestor's public prop. Typed synchronous owner callbacks let a child request updates without mutating its props; [the callback reference](../../reference/callbacks.md) describes the supported slice and profile limits.

## Supported composition examples

[Boolean props and callbacks](../../../examples/reactivity/examples/BoolCallbacks.gsx) demonstrates a typed
checkbox operation forwarded to its original owner. The separate
[static async composition](../../../examples/async/StaticComponents.gsx) profile demonstrates
parent-driven requests and an independent sibling with separate static lifetimes.
[Independent async children](../../../examples/async/IndependentChildren.gsx) adds two invocations
of one component: separate changes can publish independently, while one shared
change stays coherent. Read [async component ownership](ownership.md).
These supported slices do not imply arbitrary combinations of keyed, async
and callback ownership.

## Choose a working example
Start with [the counter](../../../examples/README.md), [reactive props](../../../examples/reactivity/examples/ReactiveProps.gsx) and [keyed users](../../../examples/reactivity/examples/KeyedUsers.gsx). Consult [component reference](../../reference/components.md) before using syntax from another JSX framework.

## Conditional lifetimes

The [Show slice](conditional-children.md) mounts one component from a
synchronous boolean condition, removes its DOM on hide and resets its local
state on remount. It does not supply nested Show, fallback UI, keyed dynamic
component types or general Loading/Errored/Reveal boundaries.
## Zero-argument callbacks

A reusable component can accept a synchronous `fn()` callback when it only
needs to notify its parent that an intent occurred. The parent keeps ownership
of its signal and defines the callback; the child invokes it from its event.
See the source-backed [ResetButton example](../../../examples/callbacks/ResetButton.gsx)
and its live [demo](../../../examples/callbacks/ResetButton.gsx).

<!-- gandr:example {"ref":"ExampleZeroArgCallbacksPlayer"} -->

**`examples/callbacks/ResetButton.gsx`**

```gsx
// A zero-argument callback is useful when a child only signals an intent.
// The parent owns the mutable signal; the child only receives the callback.
fn ResetButton<onReset: fn()>() {
    return (
        <button onClick={() => onReset()}>Reset</button>
    );
}

fn App() {
    signal count = 3;
    fn reset() { count = 0; }
    return (
        <main>
            <p>{count}</p>
            <button onClick={() => count++}>Increment</button>
            <ResetButton onReset={reset} />
        </main>
    );
}
```
<!-- /gandr:example -->

## Passing a typed result back

A callback can carry a whole flat record, rather than requiring one callback
per field. In the [profile editor](../../../examples/components/RecordCallback.gsx), the child
passes a `Profile` to `fn(Profile)` and the parent replaces its own signal.
The child still reads its prop without gaining permission to modify it.

<!-- gandr:example {"ref":"ExampleRecordCallbackPlayer"} -->

**`examples/components/RecordCallback.gsx`**

```gsx
struct Profile { name: string, age: i64 }

fn ProfileEditor<onSave: fn(Profile)>(profile: Profile) {
    return (
        <button
            onClick={() => onSave(Profile { name: "Bea", age: 38 })}
        >Save profile</button>
    );
}

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    fn save(next: Profile) { profile = next; }
    return (
        <main>
            <ProfileEditor profile={profile} onSave={save} />
            <p>{profile.name} ({profile.age})</p>
        </main>
    );
}
```
<!-- /gandr:example -->

Callbacks can also carry a declared nested record. The child receives an owned
value snapshot and the parent handler remains the authority that assigns its
signal; ordinary parent reads stay committed until publication.

<!-- gandr:example {"ref":"ExampleNestedRecordCallbackPlayer"} -->

**`examples/components/NestedRecordCallback.gsx`**

```gsx
struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn ProfileEditor<onChange: fn(Profile)>(profile: Profile) {
    return (
        <section>
            <button
                onClick={
                    () => onChange(
                        Profile {
                            address: Address {
                                city: "Boulder",
                                active: true,
                                visits: profile.address.visits + 1
                            }
                        }
                    )
                }
            >Send changed profile</button>
            <button onClick={() => onChange(profile)}>Repeat profile</button>
        </section>
    );
}

fn App() {
    signal profile: Profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    fn receive(next: Profile) {
        profile = next;
    }
    return (
        <section>
            <p>City: {profile.address.city}</p>
            <p>Active: {profile.address.active}</p>
            <p>Visits: {profile.address.visits}</p>
            <ProfileEditor profile={profile} onChange={receive} />
        </section>
    );
}
```
<!-- /gandr:example -->

This exact nominal `Profile` callback carries nested city, boolean and visit
values as one owned snapshot. The parent assigns the received value; the child
cannot mutate its read-only prop or retain an escaping callback.

Callbacks also preserve [imported enum types](../../../examples/components/EnumCallback.gsx),
such as the locale from a generated message library. See the
[callback reference](../../reference/callbacks.md) for the supported signatures.

### Callbacks in keyed rows

The bounded keyed renderer accepts a typed callback prop inside a keyed row.
The callback may be forwarded to a child while a callback declared by the row
keeps its own local signal:

```gsx
fn Forward<onChange: fn(i64)>() {
    return <button onClick={() => onChange(1)}>Forward</button>;
}

fn UserRow<onChange: fn(i64)>(user: User) {
    signal clicks = 0;
    fn rowLocal(value: i64) { clicks += value; }
    return <><Forward onChange={onChange} /><Forward onChange={rowLocal} /></>;
}
```

Key reordering retains the row-local signal and retired row generations reject
late events. A descendant may also use [`from`](../../reference/context.md) to
resolve a callback prop from its nearest rendered ancestor, including a keyed
row. The handler retains its original parent or row owner. This does not add
escaping or asynchronous callbacks. The complete source
and native/Wasm proof are in
[KeyedCallbacks.gsx](../../../examples/reactivity/KeyedCallbacks.gsx).


### Parent-supplied calculations

A child can also receive a pure returning projection. Its single return
expression is specialized by the compiler and retains dependencies on signals
captured from the parent. Scalar inputs and declared record inputs are
supported, with scalar or bounded owned-text results. See
[returning projections](../../reference/callbacks.md#returning-projections) for
the current restrictions and record-input example.

#### Record-input projection

The record argument is nominal and remains owned by the parent. The projection
returns only a scalar value; it is not a stored function or a child-state
handle.

<!-- gandr:example {"ref":"ExampleReturningRecordProjectionPlayer"} -->

**`examples/components/ReturningRecordProjection.gsx`**

```gsx
// A pure returning projection may inspect a nominal record input. The record
// remains owned by the parent; only the scalar projection result is rendered.
struct Identity { name: string }
struct Profile { identity: Identity, age: i64 }

fn ProfileBadge<check: fn(Profile) -> bool>(profile: Profile) {
    return
    <p>{check(profile) ? "adult": "minor"}</p>
    ;
}

fn ProfileName<nameOf: fn(Profile) -> string>(profile: Profile) {
    return <p>{nameOf(profile)}</p>;
}

fn ProfileNameLength<lengthOf: fn(Profile) -> i64>(profile: Profile) {
    return <p>{lengthOf(profile)}</p>;
}

fn App() {
    signal profile = Profile { identity: Identity { name: "Ada" }, age: 17 };
    signal threshold = 18;
    fn isAdult(value: Profile) -> bool {
        return value.age >= threshold && value.identity.name.len > 0;
    }
    fn profileName(value: Profile) -> string { return value.identity.name; }
    fn profileNameLength(value: Profile) -> i64 { return value.identity.name.len; }
    return (
        <main>
            <ProfileBadge profile={profile} check={isAdult} />
            <ProfileName profile={profile} nameOf={profileName} />
            <ProfileNameLength profile={profile} lengthOf={profileNameLength} />
            <button onClick={
                () => profile = Profile {
                    identity: Identity { name: "Bea π 🪿" },
                    age: 21
                }
            }>Promote</button>
            <button onClick={() => threshold = 16}>Lower threshold</button>
        </main>
    );
}
```
<!-- /gandr:example -->

### Focus an owned element

Use a [typed DOM ref](../../reference/refs.md) when an event needs to focus a
specific element in its own component instance. Refs identify browser elements;
use ordinary typed callbacks for changes to application state. Server rendering
does not perform the browser operation. The current ref slice is static and
synchronous; the reference lists supported events and lifetime limits.

A standalone checked `field.blur()` can also release focus. The
[blur source](/learn/examples/ref-blur) observes its deferred focusout update and
uses the same scoped ref lifetime. Blur handlers currently contain only that
operation; the focus-and-scalar-write extension does not apply to blur.
