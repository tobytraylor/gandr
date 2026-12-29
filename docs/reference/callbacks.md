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

## Callbacks across owned views

Private async-view conditional children can receive a synchronous `fn()`
callback from their application owner. In the
[shared-state project](../../examples/async_app_state/README.md), either view
updates the same root signal; switching views resets local state without
recreating the Wasm instance. A callback event from a retired view generation is
rejected. The callback itself remains synchronous. This proof does not admit
suspending callbacks, shared state across separate route modules, or every
richer callback signature in the async-view profile.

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

Async callbacks remain outside this synchronous slice. Nested record arguments
are bounded to declared string, boolean and
integer leaves and preserve the parent's ownership authority.

## Publication and forwarding

Callback writes enter the owner's pending write queue. Ordinary reads remain committed until publication, and compound assignment targets use queued values. Forwarding a callback through another typed component retains the original owner; separate component instances retain separate state.

Callbacks are invoked from synchronous events. They are not stored runtime closures, and cannot be rendered as values, put into signals or used as ordinary expression data. The compiler rejects signature mismatches, invalid captures and writes outside the owning source.

## Current limits

This slice supports zero arguments or one integer, boolean, bounded string,
declared nested-record or imported-enum parameter and synchronous signal assignments. Async callbacks,
optional or dynamically selected callbacks and general cleanup are
pending. Typed callback props are supported in bounded keyed rows. Parent-owned
callbacks may be forwarded through a row, and row-declared callback bodies may
update row-local synchronous signals. Reordering preserves keyed row state,
while events carrying a retired row generation are rejected. Callback context
declared with [`from`](context.md) can resolve the nearest public callback prop
inside a synchronous keyed row while preserving its original owner. Returning
callback context is supported in the default synchronous profile with the same
bounded pure signatures as returning callback props: the nearest named provider
is selected, its result is specialized in the consumer, and its declaring component keeps
ownership. Keyed returning context, async, escaping and collection-profile
callbacks remain outside this slice. See [inherited keyed callbacks](../../examples/reactivity/KeyedContextCallbacks.gsx)
and the [returning context example](../../examples/components/ReturningContextCallback.gsx).

The source-backed example is
[KeyedCallbacks.gsx](../../examples/reactivity/KeyedCallbacks.gsx), with
native and generated-client Wasm coverage in `tests/keyed_callbacks.py` and
`tests/keyed_callbacks.mjs`.

See [components and props](components.md), [scheduling](flush.md) and [component composition](../design/release-plan.md) for the wider composition work.

## Callback argument snapshots

Each synchronous callback invocation copies its argument at entry into
block-local storage. A later [`flush()`](flush.md) in that callback cannot make a following
statement reread a changed signal. Each invocation has its own snapshot, so two
calls in one event may observe different committed values after the first call
flushes. The owner remains the component that declared the callback; this does
not create a provider, escaping value or new lifetime API.

<!-- gandr:example {"ref":"ExampleCallbackArgumentSnapshotsPlayer"} -->

**`examples/components/CallbackArgumentSnapshot.gsx`**

```gsx
fn Child<onChange: fn(i64)>(value: i64) {
    return
    <button onClick={() => onChange(value)}>Run</button>
    ;
}

fn DoubleChild<onChange: fn(i64)>(value: i64) {
    return
    <button onClick={() => { onChange(value); onChange(value); }}>Run twice</button>
    ;
}

fn StringChild<onChange: fn(string)>(value: string) {
    return
    <button onClick={() => onChange(value)}>Run text</button>
    ;
}

fn LiteralChild<onChange: fn(string)>() {
    return
    <button onClick={() => onChange("literal π 🪿")}>Run literal</button>
    ;
}

fn BoolChild<onChange: fn(bool)>(value: bool) {
    return
    <button onClick={() => onChange(value)}>Run flag</button>
    ;
}

struct Profile { count: i64 }

fn RecordChild<onChange: fn(Profile)>(value: Profile) {
    return
    <button onClick={() => onChange(value)}>Run record</button>
    ;
}

fn App() {
    signal count = 0;
    signal seen = -1;
    signal text = "before π 🪿";
    signal seenText = "none";
    signal returnedText = "none";
    signal profile = Profile { count: 4 };
    signal seenRecord = -1;
    signal flag = false;
    signal seenFlag = true;
    fn parent(value: i64) {
        count = value;
        flush() { count += 1; }
        seen = value;
    }
    fn parentText(value: string) {
        text = value;
        flush() { text = "after"; }
        seenText = value;
        returnedText = flush() { text = "after-again"; value };
    }
    fn parentRecord(value: Profile) {
        profile = value;
        flush() { profile = Profile { count: value.count + 1 }; }
        seenRecord = value.count;
    }
    fn parentFlag(value: bool) {
        flag = value;
        flush() { flag = !value; }
        seenFlag = value;
    }
    return (
        <main>
            <p>Count: {count}</p>
            <p>Captured count: {seen}</p>
            <p>Current text: {text}</p>
            <p>Captured text: {seenText}</p>
            <p>Returned text: {returnedText}</p>
            <p>Profile count: {profile.count}</p>
            <p>Captured profile count: {seenRecord}</p>
            <p>Flag: {flag}</p>
            <p>Captured flag: {seenFlag}</p>
            <Child value={count} onChange={parent} />
            <DoubleChild value={count} onChange={parent} />
            <StringChild value={text} onChange={parentText} />
            <RecordChild value={profile} onChange={parentRecord} />
            <LiteralChild onChange={parentText} />
            <BoolChild value={flag} onChange={parentFlag} />
        </main>
    );
}
```
<!-- /gandr:example -->

The example shows `Count: 1` with `Captured count: 0` after **Run**, then
`Count: 3` with `Captured count: 2` after **Run twice**. Text and record values
retain their invocation-entry values through the intervening flushes, including
the literal `literal π 🪿`. This is default synchronous callback behavior;
async, collection-profile and keyed returning-context limits remain unchanged.


## Returning projections

Use a returning callback when a child needs a pure calculation supplied by its
parent. Supported signatures take zero or one `i64`, `bool`, bounded owned
`string`, nominal imported fieldless enum, or declared record argument and
return `i64`, `bool` or bounded owned `string`, with a single `return`
expression. The compiler specializes that expression where the child renders
it; it does not allocate a runtime closure.

In this example, both Amount and Offset change the displayed result. Amount
is an explicit argument; Offset is captured from the parent. Both remain
reactive dependencies even though the expression appears inside Formatter.

<!-- gandr:example {"ref":"ExampleReturningCallbacksPlayer"} -->

**`examples/components/ReturningCallback.gsx`**

```gsx
// A returning callback is a local, synchronous projection.  Its owner remains
// the parent, while the child may use the projected value in its output.
fn Formatter<format: fn(i64) -> i64>(amount: i64) {
    return <p>{format(amount)}</p>;
}

fn App() {
    signal amount = 3;
    signal offset = 10;
    fn formatAmount(value: i64) -> i64 { return value + offset; }
    return (
        <main>
            <button onClick={() => amount += 1}>Amount</button>
            <button onClick={() => offset += 1}>Offset</button>
            <Formatter amount={amount} format={formatAmount} />
        </main>
    );
}
```
<!-- /gandr:example -->

Returning projections are synchronous render expressions. They cannot call
helpers, capture resource handles, mutate state, escape as stored function
values, or run as async callbacks. Ordinary void callbacks remain the way a
child requests an update from its owner.

### Imported enum inputs

Returning projections preserve the nominal identity of imported fieldless
enums. The child receives the enum argument without converting it to an
integer, and a captured parent signal remains a dependency of the specialized
expression. Assigning a different member updates the scalar result; assigning
the same member is suppressed.

<!-- gandr:example {"ref":"ExampleReturningEnumProjectionPlayer"} -->

**`examples/components/ReturningEnumProjection.gsx`**

```gsx
import messages from "../server_enums/messages";

fn LocaleScore<score: fn(messages::Locale) -> i64>(locale: messages::Locale) {
    return
    <p>{score(locale)}</p>
    ;
}

fn App() {
    signal locale = messages::Locale.en;
    signal offset = 10;
    fn score(value: messages::Locale) -> i64 {
        return value == messages::Locale.es ? offset + 2: offset;
    }
    return (
        <main>
            <LocaleScore locale={locale} score={score} />
            <button onClick={() => locale = messages::Locale.es}>Spanish</button>
            <button onClick={() => locale = messages::Locale.en}>English</button>
            <button onClick={() => offset += 1}>Offset</button>
        </main>
    );
}
```

**`examples/server_enums/messages.goose`**

```goose
namespace messages;

enum Locale { en, fr, es }
```
<!-- /gandr:example -->

The source group is code-only. Native and generated-client Wasm checks cover
resumption, enum and captured-scalar updates, equal-assignment suppression,
disposal, and rejection of a distinct nominal enum. Async-view, actions,
collection profiles, helper/resource calls and escaping callbacks remain
unsupported.

### Imported enum results

Returning projections may also return a nominal imported fieldless enum. The
result remains the declared enum type rather than becoming an integer, and
captured parent dependencies continue to update the child output. Assigning
the same source enum member again does not publish a change.

<!-- gandr:example {"ref":"ExampleReturningEnumResultPlayer"} -->

**`examples/components/ReturningEnumResult.gsx`**

```gsx
import messages from "../server_enums/messages";

fn LocaleResult<choose: fn(messages::Locale) -> messages::Locale>(
    locale: messages::Locale
) {
    return
    <p>{choose(locale)}</p>
    ;
}

fn App() {
    signal locale = messages::Locale.en;
    signal preferSpanish = false;
    fn choose(value: messages::Locale) -> messages::Locale {
        return preferSpanish ? messages::Locale.es: value;
    }
    return (
        <main>
            <LocaleResult locale={locale} choose={choose} />
            <button onClick={() => locale = messages::Locale.es}>Spanish</button>
            <button onClick={() => locale = messages::Locale.en}>English</button>
            <button onClick={() => preferSpanish = true}>Prefer Spanish</button>
        </main>
    );
}
```

**`examples/server_enums/messages.goose`**

```goose
namespace messages;

enum Locale { en, fr, es }
```
<!-- /gandr:example -->

The source group is a live example with a two-file authored closure. Native
SSR remains inert; generated-client Wasm checks resume without initial writes,
enum and captured-dependency updates, equal-assignment suppression, disposal,
and rejection of a same-shaped but nominally different enum. Helper/resource
calls, escaping callbacks, event projections and async profiles remain
unsupported.

### Declared record inputs

A record input is nominal and remains owned by the parent. The record is passed
to the specialized expression; it is not stored as a function value or added to
the child's resumable state. Nested record members and bounded text members use
the existing record-member limits, while record-valued results remain outside
this projection slice.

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


### Boolean, string and zero-argument projections

A calculation can return a different scalar type from its input: for example,
`fn(i64) -> bool` tests a number, while `fn(bool) -> string` chooses a label.
A zero-argument projection can read a captured parent signal without adding a
meaningless parameter. Owned string results preserve their UTF-8 bytes through
server resumption and later updates.

<!-- gandr:example {"ref":"ExampleReturningCallbackScalarsPlayer"} -->

**`examples/components/ReturningCallbackScalars.gsx`**

```gsx
fn BoolFormatter<format: fn(bool) -> bool>(value: bool) {
    return <p>{format(value)}</p>;
}

fn StringFormatter<format: fn() -> string>() {
    return <p>{format()}</p>;
}

fn MixedBool<format: fn(i64) -> bool>(value: i64) {
    return <p>{format(value)}</p>;
}

fn MixedString<format: fn(bool) -> string>(value: bool) {
    return <p>{format(value)}</p>;
}

fn StringInput<format: fn(string) -> string>(value: string) {
    return <p>{format(value)}</p>;
}

fn ZeroInt<format: fn() -> i64>() {
    return <p>{format()}</p>;
}

fn ZeroBool<format: fn() -> bool>() {
    return <p>{format()}</p>;
}

fn App() {
    signal enabled = true;
    signal amount = 3;
    signal label = "Bea π 🪿";
    fn invert(value: bool) -> bool { return !value; }
    fn currentLabel() -> string { return label; }
    fn positive(value: i64) -> bool { return value > 0; }
    fn labelFor(value: bool) -> string { return value ? label : "off"; }
    fn echo(value: string) -> string { return value; }
    fn answer() -> i64 { return amount; }
    fn enabledValue() -> bool { return enabled; }
    return (
        <main>
            <button onClick={() => enabled = false}>Disable</button>
            <button onClick={() => label = "Ada 🪿"}>Rename</button>
            <button onClick={() => amount = 0}>Zero amount</button>
            <BoolFormatter value={enabled} format={invert} />
            <StringFormatter format={currentLabel} />
            <MixedBool value={amount} format={positive} />
            <MixedString value={enabled} format={labelFor} />
            <StringInput value={label} format={echo} />
            <ZeroInt format={answer} />
            <ZeroBool format={enabledValue} />
        </main>
    );
}
```
<!-- /gandr:example -->

These projections retain the same purity and lifetime restrictions as the
integer example. Record and imported-enum inputs are supported in the bounded
synchronous returning-projection slice; they remain ordinary void callback
inputs when used with event-style callbacks.
