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

## Shared state across views

Keep application state above the part that switches. The
[shared-state example](/learn/examples/shared-app-state) imports two child views
as real GSX files, passes a live root value down and a synchronous increment
callback back up, and uses [`Show`](../../reference/show.md) to select the view. Root state survives a
switch; each remounted child starts with fresh local state. One SSR-resumed
Wasm instance owns the tree. The example uses the private async-view profile,
not a URL/history router or a synchronous-only application entry.

## Conditional lifetimes

The [Show slice](conditional-children.md) mounts one component from a
synchronous boolean condition, removes its DOM on hide and resets its local
state on remount. It does not supply nested Show, fallback UI, keyed dynamic
component types or general Loading/Errored/Reveal boundaries.
## Send an intent or a typed value to the owner

The [component callback walkthrough](/learn/examples/callbacks) groups the
complete source variants in one progression. A callback gives the child an
operation; it does not give the child permission to assign to a readonly prop.
The parent still owns the writable signal and decides how to change it.

Start with [a reset intent](/learn/examples/callbacks#zero-argument-callbacks):
the child invokes `fn()` and the owner resets its counter. Add a typed argument
when the owner needs a new value or an identity. The main callback source sends
a user id; the owner uses it to update its own count.

Then follow these transitions:

- [Forward a boolean](/learn/examples/callbacks#bool-callbacks) through two child
  boundaries. Two owners keep independent state; forwarding does not create a
  shared writable cell.
- [Send text](/learn/examples/callbacks#string-callbacks) from a literal or a live
  prop. The callback reads the value at the event's supported snapshot; a prop
  is not an escaping pointer to arbitrary mutable storage.
- [Send a record](/learn/examples/callbacks#record-callback), then a
  [nested record](/learn/examples/callbacks#nested-record-callback), when one
  update should replace several related fields together. The declared record
  type is the contract, not just a coincidentally matching set of fields.
- [Send an enum](/learn/examples/callbacks#enum-callback) when the owner accepts
  a fixed set of choices. Its nominal imported type must match on both sides.

These are synchronous event operations. A callback that *returns a projection*
for rendering follows a different contract below; async server actions likewise
have their own ownership and completion rules.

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
