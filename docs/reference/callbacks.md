---
title: "Component callbacks / Gandr"
description: "Typed synchronous callbacks keep component updates with their owner."
eyebrow: "COMPONENT REFERENCE"
---

# Component callbacks

Give a child an operation to invoke while keeping its data props read-only.

## A typed operation from the owner

The default synchronous profile supports zero-argument callbacks (`fn()`) and
generic callback parameters of type `fn(i64)`, `fn(bool)`, bounded
`fn(string)`, a flat or declared nested record, or an imported enum. A parent supplies a named nested
handler. Declare the handler after the signals it captures, following Goose's
declaration order. The compiler specializes the callback into the owning
component's event instructions.

Use `fn()` when the child only reports an intent and does not need a value:
the parent can define `fn reset() { count = 0; }` and pass it to a
`<ResetButton onReset={reset} />`. The callback remains synchronous and owner
scoped; passing an argument to `fn()` or omitting the argument for a typed
callback is a compile-time error. See the [zero-argument callback example](../../examples/callbacks/ResetButton.gsx).

<!-- gandr:example {"ref":"ExampleCallbacksPlayer"} -->

**`examples/reactivity/examples/Callbacks.gsx`**

```gsx
// Typed synchronous callbacks are specialized into the owner's event graph.
struct User { id: i64, age: i64 }

fn UserRow<onBirthday: fn(i64)>(user: User) {
    return (
        <li>
            <span>{user.age}</span>
            <button onClick={() => onBirthday(user.id)}>Birthday</button>
        </li>
    );
}

fn App() {
    signal count = 0;
    signal user = User { id: 7, age: 32 };
    fn birthday(id: i64) { count += id; }
    return (
        <main>
            <p>{count}</p>
            <UserRow user={user} onBirthday={birthday} />
        </main>
    );
}
```
<!-- /gandr:example -->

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

This is the exact compile-checked [callback example](../../examples/reactivity/examples/Callbacks.gsx). Its child reads a live record prop and requests an update through the supplied operation. The callback does not grant permission to mutate that prop.

## Boolean callbacks and checked values

A child may receive a live read-only boolean prop and request updates through a
typed `fn(bool)` owner callback. Forwarding preserves that signature and owner;
integer/boolean mismatches are rejected. Independent owner instances keep their
own state.

<!-- gandr:example {"ref":"ExampleBoolCallbacksPlayer"} -->

**`examples/reactivity/examples/BoolCallbacks.gsx`**

```gsx
fn Toggle<onChange: fn(bool)>(active: bool) {
    return (
        <label>
            <input
                type="checkbox"
                checked={active}
                onChange={(event) => onChange(event.currentTarget.checked)}
            />
            <span>{active}</span>
        </label>
    );
}

fn Forward<onChange: fn(bool)>(active: bool) {
    return (
        <Toggle active={active} onChange={onChange} />
    );
}

fn Owner() {
    signal active = false;
    fn setActive(value: bool) {
        active = value;
    }
    return (
        <section>
            <Forward active={active} onChange={setActive} />
            <p>Enabled: {active}</p>
        </section>
    );
}

fn App() {
    return (
        <main>
            <Owner />
            <Owner />
        </main>
    );
}
```
<!-- /gandr:example -->

This is the exact compile-checked [boolean callback example](../../examples/reactivity/examples/BoolCallbacks.gsx).
It uses the supported [checkbox event](../learn/building/checkboxes.md) checked value,
without granting the child permission to assign its prop.

## Bounded text callbacks

The same static callback form also accepts `fn(string)`. The child receives a
bounded, owned UTF-8 value and invokes the parent's handler from a synchronous
event. Literal arguments and live string props are copied into the callback's
owned staging value; the child still cannot mutate the prop or retain an
escaping callback. Equal text writes are suppressed during publication, and
invalid UTF-8 or over-capacity values are rejected.

<!-- gandr:example {"ref":"ExampleStringCallbacksPlayer"} -->

**`examples/reactivity/StringCallbacks.gsx`**

```gsx
fn MessageButton<onMessage: fn(string)>(label: string, text: string) {
    return (
        <button onClick={() => onMessage(text)}>{label}</button>
    );
}

fn StringCallbacks() {
    signal first = "one";
    signal second = "two";
    signal source = "live";
    fn setFirst(value: string) { first = value; }
    fn setSecond(value: string) { second = value; }
    return (
        <main>
            <MessageButton
                label="Literal message"
                text="hello"
                onMessage={setFirst}
            />
            <MessageButton
                label="Live message"
                text={source}
                onMessage={setSecond}
            />
            <button onClick={() => source = "updated"}>Update source</button>
            <p>{first}</p>
            <p>{second}</p>
        </main>
    );
}

fn App() { return (
        <StringCallbacks />
    );
}
```
<!-- /gandr:example -->

This is the exact source-backed [string callback example](../../examples/reactivity/StringCallbacks.gsx).
It shows both a literal message and a live signal passed through `fn(string)`;
it does not introduce a separate event ABI or a general function-value type.

## Record and enum callbacks

Use `fn(Profile)` when a child reports several related values together. The
parent handler receives the same declared record, including bounded nested
string, boolean and integer leaves, and stages one replacement. The compiler checks the exact nominal record type;
an unrelated record with similar fields is not interchangeable.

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

An imported Goose enum retains its identity too. In this example the generated
message library defines `messages::Locale`; both the child operation and parent
handler use that exact type. There is no integer conversion at the callback.

<!-- gandr:example {"ref":"ExampleEnumCallbackPlayer"} -->

**`examples/components/EnumCallback.gsx`**

```gsx
import messages from "../../build/packages/i18n";

fn LocalePicker<onLocale: fn(messages::Locale)>(
    locale: messages::Locale
) {
    return (
        <button
            onClick={() => onLocale(messages::Locale.es)}
        >{messages::welcome(locale, "Ada")}</button>
    );
}

fn App() {
    signal locale = messages::Locale.en;
    fn setLocale(next: messages::Locale) { locale = next; }
    return (
        <main>
            <LocalePicker locale={locale} onLocale={setLocale} />
            <button
                onClick={() => locale = messages::Locale.en}
            >English</button>
        </main>
    );
}
```
<!-- /gandr:example -->

Async callbacks and keyed-row callback props remain outside this synchronous
slice. Nested record arguments are bounded to declared string, boolean and
integer leaves and preserve the parent's ownership authority.

## Publication and forwarding

Callback writes enter the owner's pending write queue. Ordinary reads remain committed until publication, and compound assignment targets use queued values. Forwarding a callback through another typed component retains the original owner; separate component instances retain separate state.

Callbacks are invoked from synchronous events. They are not stored runtime closures, and cannot be rendered as values, put into signals or used as ordinary expression data. The compiler rejects signature mismatches, invalid captures and writes outside the owning source.

## Current limits

This slice supports zero arguments or one integer, boolean, bounded string,
declared nested-record or imported-enum parameter and synchronous signal assignments. Async callbacks, callback
results, optional or dynamically selected callbacks and general cleanup are
pending. Callback props inside keyed rows are rejected until their
owner-generation behavior is implemented and tested. The separate async-view
and experimental client-collection profiles do not support these callback
props.

See [components and props](components.md), [scheduling](flush.md) and [component composition](../design/release-plan.md) for the wider composition work.
