---
title: "effect / Gandr"
description: "A tracked computation followed by an untracked action."
eyebrow: "LANGUAGE REFERENCE"
---

# effect

A tracked computation followed by an untracked action.

In the runnable examples below, select Preview to use the controls. Program
prints appear in the Output panel beneath the preview, including the initial
effect run. Clear empties the displayed output without resetting application state.
This shows browser program output; server logs stay in the server terminal.

## Authoring form
Effects use Goose-style trailing blocks. The input expression declares tracked dependencies; the block receives its committed result. Reads inside the apply block do not automatically extend the trigger.

<!-- gandr:example {"ref":"DocEffectSource"} -->
```gsx
effect(doubled) { value => print(value); }
```
<!-- /gandr:example -->

## Scheduling
Effects run after a coherent state commit and DOM publication. Unchanged trigger values are suppressed and disposed callbacks are guarded. Event streams retain distinct occurrence semantics rather than signal equality suppression.

## Helpers in a private async view

A private, single-owner `--async-view` component can call synchronous Goose
helpers using `i64`, `bool` or bounded UTF-8 string triggers and arguments.
String helper parameters use ordinary Goose `const u8[:]` slices, with generated
temporaries valid for the duration of the call. Equal text suppresses another
apply, including empty strings. The same `--support` file
supplies async capabilities and effect helpers, with its explicit or derived
support namespace. Native SSR does not call helper bodies; activation runs the
initial effects against the restored view. Pending or failed work retains the
previous view; successful DOM publication precedes changed helper effects.

The private static async-view slice now also admits the existing scalar cleanup
form for `i64`/`bool` handles and captured scalar arguments. Cleanup is
registration-time, reverse-ordered, exactly-once, and runs only after the owner
is closed on disposal. String-trigger cleanup and text cleanup arguments remain
unsupported. Additional component instances, UI or keyed boundaries, actions,
server functions, streaming and asynchronous cleanup remain excluded. See the
[scalar source example](/learn/examples/async-view-effect-helpers),
[string source example](/learn/examples/async-view-string-effects) and
[qualified contract](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B008.md).

## Ordinary helper calls and cleanup

The private job-free conditional owner also accepts print effects and selected
synchronous helpers, without async functions or task programs. Supply
`--async-view SOURCE.gsx --support EFFECTS.goose` for helper calls or cleanup;
the source must contain an unkeyed [`Show`](show.md) and keep stored state scalar.
Cleanup retains copied `i64`/`bool` handles and arguments, runs before a branch's
DOM is removed, and is balanced on client disposal. Changed-trigger cleanup
still runs before the next apply; new effects see the published DOM. Native SSR
does not run these effects. Lifecycle hooks, refs, async work and general
captures remain outside this private slice. See [profile selection](compiler.md).

The default synchronous profile can call ordinary Goose functions from a selected support module. Pass the module through `--support` and, when needed, `--support-namespace`. Goose checks the generated calls against the module's real signatures; helper names are not reserved language operations.

<!-- gandr:example {"ref":"ExampleEffectCleanupPlayer"} -->

**`examples/reactivity/EffectCleanup.gsx`**

```gsx
fn App() {
    signal count = 0;

    effect(count) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle =>
            unsubscribe(handle);
        }
        let secondary = subscribe(value + 1);
        cleanup(secondary) { handle =>
            unsubscribe(handle);
        }
    }

    return (
        <main>
            <h1>Effect cleanup</h1>
            <p>{count}</p>
            <button onClick={() => count += 1}>Increment</button>
            <button onClick={() => count = count}>Keep count</button>
        </main>
    );
}
```
<!-- /gandr:example -->

A helper can return a scalar `i64` handle. Register it with `cleanup(handle) { value => release(value); }`, using the actual cleanup helper's name. A boolean payload can be selected explicitly with `let subscription: bool = subscribeFlag(value);`; the same cleanup form then passes a `bool` to the registered helper. An effect can contain multiple helper-local/cleanup pairs. The compiler retains each handle outside serialized application state and releases them in reverse registration order before the next changed apply or on disposal. Equal trigger values retain the current resources. Native SSR does not acquire them; browser activation performs the first apply.

Read the [ordinary Goose support module](../../examples/reactivity/effect-support.goose) used by this example. Its function names and resource table are application code, not built-in subscribe/unsubscribe operations.

## Typed cleanup payload

An explicit `bool` annotation retains a boolean payload rather than the default
integer handle. This complete example uses ordinary Goose helpers for setup
and cleanup; pass the support file to the compiler with `--support` and
`--support-namespace bool_effect_support`.

<!-- gandr:example {"ref":"ExampleEffectBoolCleanupPlayer"} -->

**`examples/reactivity/EffectBoolCleanup.gsx`**

```gsx
fn App() {
    signal enabled = false;
    effect(enabled) {
        value =>
        let subscription: bool = subscribeFlag(value);
        cleanup(subscription) { handle =>
            unsubscribeFlag(handle);
        }
    }
    return (<main><p>{enabled}</p><button onClick={() => enabled = !enabled}>Toggle</button></main>);
}
```

**`examples/reactivity/effect-bool-support.goose`**

```goose
namespace bool_effect_support;
import std;
var subscriptions: bool[8] = [false; 8];
var next_slot: i64 = 0;
fn subscribeFlag(value: bool) -> bool { if next_slot < subscriptions.len { subscriptions[next_slot] = value; next_slot += 1; } print("bool subscribe ", value); return value; }
fn unsubscribeFlag(handle: bool) { print("bool unsubscribe ", handle); }
```

<!-- /gandr:example -->

The first apply logs `bool subscribe false`. Toggling cleans up `false` before
subscribing with `true`; disposal cleans up the current payload once. Native
SSR does not run these browser effects. This support-module example is shown
as code; its lifecycle is exercised by the native/Wasm test.

## Capture cleanup arguments

A cleanup helper can receive additional integer or boolean arguments after its
handle. Gandr evaluates and copies these arguments when the cleanup is
registered. Cleanup therefore receives the values associated with that
registration, even after the component's signals change.

<!-- gandr:example {"ref":"ExampleEffectCapturedCleanupPlayer"} -->

**`examples/reactivity/EffectCapturedCleanup.gsx`**

```gsx
fn App() {
    signal count = 0;

    effect(count) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle =>
            unsubscribe(handle, value);
        }
        let flag = subscribeFlag(value > 0);
        cleanup(flag) { handle =>
            unsubscribeFlag(handle, value > 0);
        }
    }

    return (
        <main>
            <h1>Captured effect cleanup</h1>
            <p>{count}</p>
            <button onClick={() => count += 1}>Increment</button>
            <button onClick={() => count = count}>Keep count</button>
        </main>
    );
}
```

**`examples/reactivity/effect-captured-support.goose`**

```goose
namespace captured_effect_support;
import std;

var active:      bool[64] = [false; 64];
var values:      i64[64]  = [0; 64];
var next_handle: i64      = 1;
var flag_active: bool[64] = [false; 64];
var flag_values: bool[64] = [false; 64];
var next_flag:   i64      = 1;

fn subscribe(value: i64) -> i64 {
    if next_handle >= active.len { return 0; }
    let handle = next_handle; next_handle += 1;
    active[handle] = true; values[handle] = value;
    print("captured subscribe handle=", handle, " value=", value);
    return handle;
}

fn unsubscribe(handle: i64, expected: i64) {
    if handle > 0 && handle < active.len && active[handle] {
        active[handle] = false;
        print("captured unsubscribe handle=", handle, " expected=", expected, " stored=", values[handle]);
    }
}

fn subscribeFlag(value: bool) -> i64 {
    if next_flag >= flag_active.len { return 0; }
    let handle = next_flag; next_flag += 1;
    flag_active[handle] = true; flag_values[handle] = value;
    print("captured subscribeFlag handle=", handle, " value=", value);
    return handle;
}

fn unsubscribeFlag(handle: i64, expected: bool) {
    if handle > 0 && handle < flag_active.len && flag_active[handle] {
        flag_active[handle] = false;
        print("captured unsubscribeFlag expected=", expected, " stored=", flag_values[handle]);
    }
}
```

<!-- /gandr:example -->

On a changed count, cleanup receives the previous integer and boolean values,
then the effect registers new values. The flag cleanup runs before the integer
cleanup because registrations are released in reverse order. Equal triggers
retain both registrations. These are ordinary Goose helpers selected with
`--support` and `--support-namespace captured_effect_support`.

## Owned UTF-8 cleanup captures

The synchronous profile accepts bounded owned UTF-8 cleanup arguments. Each
argument is copied at registration time, so cleanup receives the original
Unicode bytes even if an ambient label changes. In this source-backed example,
`generation` is the cleanup effect's trigger; renaming `label` alone does not
re-register either cleanup. A generation change releases old registrations in
reverse order before acquiring the new label. Disposal releases the remaining
registrations exactly once; native SSR remains inert.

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

This remains a bounded synchronous slice: owned UTF-8 is an additional cleanup
argument, not the registered scalar handle. Returned cleanup blocks, no-argument
effects, `onReady`, record captures, malformed/recoverable cleanup packets,
async-view/actions/collection profiles and general dynamic ownership remain
unsupported. Text retains the existing 256-byte UTF-8 owned-value contract.

## Current limits

Each cleanup contains one ordinary helper call whose first argument is its
registered `i64` or explicitly annotated `bool` handle. Additional helper
arguments may be `i64`, `bool`, or bounded owned UTF-8 values captured at
registration time. Keep each owned helper local paired with an explicit cleanup
registration. Text captures are copied into transient cleanup slots and passed
as validated byte views. They are not serialized application state: native SSR
does not acquire them, and browser activation performs the normal first apply.
Record captures, arbitrary closures, asynchronous cleanup, cleanup failure
recovery and general dynamic ownership are outside this profile. Existing
print-only effects require no support module. Returned cleanup blocks are not
supported; use the explicit registration form.

## Learn more
Read [reactivity](../learn/concepts/reactivity.md) and the [checked overview source](../learn/index.md) for the actual supported input and native/browser verification.


## Bounded string triggers

A bounded string signal can trigger an effect and pass its value to an ordinary Goose helper. The helper receives borrowed UTF-8 text for that call. Changed bytes rerun the effect after DOM publication; assigning equal text does not rerun it. The helper's console output is the observable effect in this example.

<!-- gandr:example {"ref":"ExampleStringEffectsPlayer"} -->

**`StringEffects.gsx`**

```gsx
// A focused effect example: string triggers use byte-wise equality and ordinary
// effect arguments still use the untracked apply body.
fn App() {
    signal topic = "alpha";
    effect(topic) { value => record(value); }
    return <>
        <p>{topic}</p>
        <button onClick={() => topic = "beta"}>Set beta</button>
        <button onClick={() => topic = "alpha"}>Set alpha</button>
    </>;
}
```


**`effect-string-support.goose`**

```goose
namespace effect_string_support;
import std;
fn record(value: const u8[:]) { print("topic=", value); }
```
<!-- /gandr:example -->

The support file is shown with the component on its example page. This uses the default synchronous profile; it does not add async effects, escaping string captures or cleanup handles other than the existing scalar handle contract.

## Imported enum triggers

The default synchronous profile also accepts a fieldless imported enum as an
effect trigger. Enum values remain nominal: `messages::Locale.en` and
`messages::Locale.es` are members of the same declared type, while an enum
from another declaration is not interchangeable. Assigning a different member
runs the effect once after the DOM update; assigning the same member is
suppressed. Native SSR keeps the effect inert, as with other browser effects.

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

This is a bounded synchronous enum-trigger slice, alongside scalar, owned
UTF-8, flat-record and nested-record triggers. It does not add enum cleanup
handles or async/collection effects. The source group is code-only; its native
and generated Wasm lifecycle is covered by the focused enum-effect proof.

## Flat-record triggers

Use `effect(profile)` to observe a whole flat record. The block receives its
committed value and can read members such as `value.age`. Equality compares the
record's semantic field values, including text contents. Repeating the same
record does not rerun the effect; changing only the name does, even when the
block prints only the age.

<!-- gandr:example {"ref":"ExampleRecordEffectPlayer"} -->

**`examples/reactivity/RecordEffect.gsx`**

```gsx
struct Profile { name: string, age: i64 }

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    effect(profile) { value => print("profile-age=", value.age); }
    return (
        <main>
            <button
                onClick={
                () => profile = Profile { name: "Bea", age: 38 }
                }
            >Update profile</button>
            <button
                onClick={
                () => profile = Profile { name: "Bea", age: 38 }
                }
            >Repeat profile</button>
            <button
                onClick={
                () => profile = Profile { name: "Cam", age: 38 }
                }
            >Rename profile</button>
            <p>{profile.name} ({profile.age})</p>
        </main>
    );
}
```
<!-- /gandr:example -->

This follows the existing whole-record tracking model. For a scalar trigger,
use `effect(profile.age)`. The scalar field dependency is rechecked from the
whole-record update, and its apply block is suppressed when that leaf is
unchanged; this is not a general property subscription.

## Nested record triggers

Declared nested records support bounded synchronous effects. `effect(profile)`
runs again when a nested string, boolean or integer leaf changes, while an
equal nested record is suppressed. A scalar nested leaf such as
`effect(profile.address.visits)` also rechecks its value and applies only when
that leaf changes. Collections, async effects, indexed nested paths and
general property subscriptions remain outside this contract.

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

The example demonstrates a name-only nested update with unchanged visits, an
identical repeat, an integer increment and a boolean activation. The whole
record effect reruns for each changed record; the scalar visits effect applies
only for the increment. This is whole-record equality/rechecking, not a claim
of fine-grained subscriptions or dynamic ownership.
