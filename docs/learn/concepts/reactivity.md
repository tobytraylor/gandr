---
title: "Reactivity / Gandr"
description: "Signals describe current values and the computations that depend on them."
eyebrow: "CONCEPTS"
---

# Reactivity

Signals describe current values and the computations that depend on them.

## Declare state and derivations
Use signal for both a writable source and a read-only derived value. A declaration with tracked inputs becomes a derivation. Read the name directly; Gandr does not require an accessor function call.

<!-- gandr:example {"ref":"ExampleIntroCounterPlayer"} -->

**`website/snippets/Counter.gsx`**

```gsx
fn Counter() {
    signal count = 0;
    signal doubled = count * 2;
    return (
        <div>
            <div>
                <span>{count}</span>
                <span>× 2 =
                    <strong>{doubled}</strong>
                </span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
```
<!-- /gandr:example -->

## Reads and staged writes
Ordinary reads observe committed state. Event writes stage in a queue, and a browser microtask publishes sources and derived values before updating the DOM and running effects. Compound writes accumulate queued values; explicit names on the right-hand side remain committed reads.

## Snapshots and effects
[untrack](../../reference/untrack.md) reads a value without following its future changes. [effect](../../reference/effect.md) separates its tracked input from an untracked action. Print-only effects work directly. The default synchronous profile also supports ordinary Goose helper calls and one explicit scalar-handle cleanup registration through a selected support module.

Cleanup arguments may also be bounded owned UTF-8 values. The value is copied
when the cleanup is registered, so cleanup receives the old text even after an
ambient label changes. In the source-backed example below, `label` is read by
the cleanup body but `generation` is the trigger: renaming the label alone does
not re-register either cleanup, while changing `generation` releases the two
old registrations in reverse order before acquiring the new label. Disposal
releases the remaining registrations exactly once; native SSR remains inert.

<!-- gandr:example {"ref":"ExampleEffectTextCleanupPlayer"} -->

**`examples/reactivity/EffectTextCleanup.gsx`**

```gsx
fn App() {
    signal label = "one";
    signal generation = 0;
    effect(label) {
        value =>
        print("label trigger ", value);
    }
    effect(generation) {
        value =>
        let subscription: i64 = subscribeLabel(label);
        cleanup(subscription) { handle =>
            unsubscribeLabel(handle, label);
        }
        let mirror: i64 = subscribeLabel(label);
        cleanup(mirror) { handle =>
            unsubscribeLabel(handle, label);
        }
    }
    return (
        <main>
            <h1>Owned text cleanup</h1>
            <p>{label}</p>
            <button onClick={() => label = "two π 🪿"}>Rename</button>
            <button onClick={() => generation += 1}>Trigger cleanup</button>
            <button onClick={() => label = label}>Keep label</button>
        </main>
    );
}
```

**`examples/reactivity/effect-text-support.goose`**

```goose
namespace text_effect_support;
import std;
var active:      bool[16] = [false; 16];
var values:      u8[16][256];
var lengths:     i64[16] = [0; 16];
var next_handle: i64     = 1;
fn subscribeLabel(value: const u8[:]) -> i64 {
    if next_handle >= active.len { return 0; }
    let handle = next_handle; next_handle += 1;
    active[handle] = true; lengths[handle] = value.len;
    for c, i in value { values[handle][i] = c; }
    print("text subscribe handle=", handle, " value=", value);
    return handle;
}
fn unsubscribeLabel(handle: i64, expected: const u8[:]) {
    if handle > 0 && handle < active.len && active[handle] {
        active[handle] = false;
        print("text unsubscribe handle=", handle, " expected=", expected, " stored=", values[handle][..lengths[handle]]);
    }
}
```

<!-- /gandr:example -->

Fieldless imported enums can also be synchronous effect triggers. The enum
declaration is nominal, so only members of the declared `Locale` type can be
assigned to the signal. A changed member applies once after the DOM publishes;
an equal member is suppressed, and native SSR does not acquire or run the
effect. This remains a bounded trigger type, not a general enum cleanup or
async effect API.

<!-- gandr:example {"ref":"ExampleEnumEffectsPlayer"} -->

**`examples/server_enums/EnumEffect.gsx`**

```gsx
import messages from "messages";

fn App() {
    signal locale = messages::Locale.en;
    effect(locale) { value => print("effect locale=", value); }
    return <main>
        <p>{locale}</p>
        <button onClick={() => locale = messages::Locale.es}>Update</button>
        <button onClick={() => locale = locale}>Keep</button>
    </main>;
}
```

**`examples/server_enums/messages.goose`**

```goose
namespace messages;

enum Locale { en, fr, es }
```
<!-- /gandr:example -->

The example is code-only and uses the actual two-file source group; its native
and generated Wasm lifecycle is verified separately from the Learn page.

This is a bounded synchronous cleanup slice, not async cleanup or general
dynamic ownership. Returned cleanup blocks, no-argument effects, `onReady`,
enum cleanup handles, records, malformed/recoverable cleanup packets, and async-view/actions/
collection profiles remain unsupported. Text uses the existing 256-byte UTF-8
owned-value contract.

Declared nested records support bounded synchronous effect triggers. A
whole-record effect reruns when a supported nested string, boolean or integer
leaf changes. A scalar field effect, including [`effect(profile.age)`](../../reference/effect.md), is
rechecked from the whole-record dependency and its apply block is suppressed
when that leaf is unchanged. This is existing field-effect behavior, not a
general property-subscription graph. The nested example separates a name-only
update, an identical repeat, an integer increment and a boolean activation so
the equality behavior stays visible.

<!-- gandr:example {"ref":"ExampleNestedRecordEffectPlayer"} -->

**`examples/reactivity/NestedRecordEffect.gsx`**

```gsx
struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn App() {
    signal profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    effect(profile) {
        value => print(
            "whole=",
            value.address.city,
            " active=",
            value.address.active,
            " visits=",
            value.address.visits
        );
    }
    effect(profile.address.visits) { value => print("visits=", value); }
    return (
        <main>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.city = "Boulder";
                    }
                }
            >Rename</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.city = "Boulder";
                    }
                }
            >Repeat</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.visits += 1;
                    }
                }
            >Increment</button>
            <button
                onClick={
                    () => update(profile) {
                        draft => draft.address.active = true;
                    }
                }
            >Activate</button>
            <p>{profile.address.city}, {profile.address.active}, {
                profile.address.visits
            }
            </p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Current tracking limits
Scalar dependencies use compiler-generated masks. Bounded keyed rows retain identity and whole-record tracking. Supported synchronous conditional memos now use their selected branch at settlement; wrapped/opaque expressions retain conservative masks. General dynamic graphs, fine-grained property subscriptions and nested reactive ownership are outside this profile. See the [scheduling reference](../../reference/flush.md) and [async guide](async.md).

## Explicit value contracts

Optional type annotations can make an intended value contract clear to a reader
or coding agent without changing reactivity. Compare the
[typed string and enum signals](/learn/examples/typed-signals) with
[typed immutable bindings](/learn/examples/typed-bindings). The latter keeps an
intentional untracked seed while its source changes; using a type annotation
never makes an ordinary let reactive or writable.

The same optional annotations can name an imported record, such as
`helpers::Profile`, when that record is already supported by the profile.
Identity stays nominal: equal fields do not make two declared record types
interchangeable. The [typed binding example](/learn/examples/typed-bindings)
uses that check for an immutable value.
