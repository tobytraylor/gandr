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

## Composition today
Static composition is supported. The keyed For slice retains child-local state and DOM across moves. Ordinary components support one required typed children slot and forwarding; [Children and slots](children.md) demonstrates live caller bindings and retained child state. Markdown templates retain their static layout contract. Typed inherited requirements are unsupported. Typed synchronous owner callbacks now let a child request updates without mutating its props; [the callback reference](../../reference/callbacks.md) describes the supported slice and profile limits.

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
