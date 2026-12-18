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
            <button
                onClick={() => count++}
            >+1</button>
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
