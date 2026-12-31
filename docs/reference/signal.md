---
title: "signal / Gandr"
description: "One declaration for writable sources and read-only derived values."
eyebrow: "LANGUAGE REFERENCE"
---

# signal

One declaration for writable sources and read-only derived values.

## Declaration
Use signal name = expression. Read name directly without an accessor call. The compiler infers a source when there are no tracked inputs and a read-only derivation when there are tracked dependencies. Async function initializers have their own owned readiness semantics.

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

## Optional type annotations

The default profile accepts explicit `i64`, `bool`, bounded `string`, declared
record, imported nominal-record and imported fieldless-enum annotations. For example,
`signal mode: helpers::Mode = helpers::Mode.warm` checks nominal enum identity;
`signal label: string = "π"` keeps the existing owned UTF-8 representation.
`signal profile: helpers::Profile = helpers::makeProfile()` uses the existing
imported record identity; a structurally similar record from another package
does not match. Annotations constrain the initializer without converting it or changing how
the compiler infers source versus memo. Mismatches point to that initializer.
See [the source example](/learn/examples/typed-signals) and
`tests/typed_signals.py` for native and generated O2-client updates.

The private async-view profile also accepts imported-enum annotations on its
existing enum-valued signals. Those annotations must match the function result
exactly. Experimental collection annotation rules remain unchanged; an
annotation does not admit a new value kind in another profile.

## Writes and publication
Only writable sources accept event writes. Writes stage until the browser microtask or an allowed explicit flush publishes a coherent frame. DOM updates precede effects. A plain variable is not a reactive notification source.

## Selected synchronous dependencies
For a synchronous derived signal containing a conditional, the compiler keeps
the full dependency union for safety and can additionally emit an active
dependency mask. The condition and currently selected branch can invalidate
the memo; an edit to an inactive branch does not evaluate it. Switching the
condition updates the active mask.

This optimization is intentionally conservative around operators, member or
index expressions, and opaque helper calls that contain a conditional. Those
expressions remain supported and use their full dependency union. It does not
yet describe dynamic component ownership or async branch lifetimes. See
[selected dependencies](../learn/concepts/conditional-dependencies.md).

## Async initializers
A defined async function may directly initialize a signal in the async-view profile. Zero-argument functions run once per owner; nonempty calls must carry tracked dependencies. Completed zero-dependency values are reused during unrelated input changes and resumed without refetch.

A ternary initializer can select between two defined async calls. Only the chosen
call starts, and inactive source changes preserve its pending job. In this first
slice the selector must be a tracked boolean expression over source signals;
arguments may use source signals or constants. Both results must have the same
type. Independent conditional async signals can share one static component,
without UI boundaries. Changing one selection retires its obsolete work while
an unrelated pending request keeps running. The previous complete view remains
until the update is ready; changing both selectors in one flush still publishes
coherently. The static profile's eight-signal limit remains in force.
See [selected dependencies](../learn/concepts/async.md#selected-async-dependencies) and
the [actual component](../../examples/branch_dependencies/App.gsx).
See also [two independent selections](../learn/concepts/async.md#independent-selected-requests)
and its [actual source](../../examples/branch_dependencies/Independent.gsx).

## Limits and related entries
Current profiles have fixed ownership and value bounds. There is no general dynamic store/field graph or complete Solid 2.0 conformance. See [untrack](untrack.md), [reactivity](../learn/concepts/reactivity.md) and [async signals](../../examples/async/Signals.gsx).


## Signed integer literals

Integer literals include the full `i64` range, from `-9223372036854775808` through
`9223372036854775807`. Values outside that range are rejected. The same bounds
apply in async functions and literal Loading fallback props. See the
[signed integer example](/learn/examples/signed-integer-literals).

## Integer compound writes

Integer source signals accept `+=`, `-=`, `*=`, `/=` and `%=` in event handlers. A compound
target reads the newest queued value; explicit names on the RHS still read the
committed value. Starting at `count=2`, `count *= 3; count *= count;` stages
`12`, then dependent memos settle at commit. Use [`update(source) { draft => ... }`](update.md)
for owned record fields; draft statements see earlier draft writes. See
[integer compound assignment](/learn/examples/compound-multiply).
