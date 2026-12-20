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

## Ordinary helper calls and cleanup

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

A helper can return a scalar `i64` handle. Register it with `cleanup(handle) { value => release(value); }`, using the actual cleanup helper's name. An effect can contain multiple helper-local/cleanup pairs. The compiler retains each handle outside serialized application state and releases them in reverse registration order before the next changed apply or on disposal. Equal trigger values retain the current resources. Native SSR does not acquire them; browser activation performs the first apply.

Read the [ordinary Goose support module](../../examples/reactivity/effect-support.goose) used by this example. Its function names and resource table are application code, not built-in subscribe/unsubscribe operations.

## Current limits

Each cleanup contains one ordinary helper call receiving its registered scalar handle. Keep each owned helper local paired with an explicit cleanup registration. General captures, asynchronous cleanup, cleanup failure recovery and general dynamic ownership are outside this profile. Existing print-only effects require no support module. Returned cleanup blocks are not supported; use the explicit registration form.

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
