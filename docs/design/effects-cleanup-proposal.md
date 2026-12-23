# General effect cleanup: proposal for discussion

Status: the explicit cleanup form below is accepted and has a bounded first
implementation. Returned cleanup blocks remain excluded. The implementation
supports scalar `i64`/`bool` handles and additional `i64`/`bool` arguments
captured at registration through an ordinary Goose `--support` module; general
closures, text/record captures, async cleanup and dynamic ownership remain
future work.

Solid2 separates tracked computation from untracked application. Its normal
cleanup is returned from the apply function, runs before the next apply or on
disposal, and effects do not run on the server. See the current
[createEffect reference](https://docs.solidjs.com/reference/solid-js/reactivity/create-effect/)
and [migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md).
This proposal preserves those behaviors without copying JavaScript syntax.

Goose function arguments are compile-time function entities and cannot be stored
or returned as runtime values. Goose defer also runs when its lexical block
exits, which would release an effect resource immediately after apply finishes.
It must keep that meaning. See the upstream
[function argument reference](https://aardappel.github.io/goose/docs/reference.html)
and its defer section. These constraints motivate an explicit owned registration.

## Recommended: explicit value and trailing cleanup block

The support module is an ordinary Goose module selected with `--support` and
copied into the generated output. The helper names are not language intrinsics;
they are resolved and type-checked by Goose after the compiler emits qualified
calls. This is the first working GSX shape:

```gsx
fn Example() {
    signal topic = 1;

    effect(topic) { value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle =>
            unsubscribe(handle);
        }
    }

    return (<p>{topic}</p>);
}
```

cleanup is a compiler-recognized registration inside apply, using the existing
Goose trailing-block style. The compiler keeps the explicit argument in an owned
cleanup frame and emits direct specialized calls. It stores neither an escaping
Goose function nor a borrowed pointer to the finished apply stack. Captured values
must satisfy supported ownership/type rules. The first scope should reject
unsupported captures/types and implicit reads from component state rather than
pretend to provide unrestricted closures.

Cleanup is paired with the apply that reached registration. It runs once before
that effect's next apply or when its owner disposes; a skipped apply registers
nothing. Multiple registrations can follow Goose defer's reverse-registration
order. Running old cleanup must precede installing its replacement. SSR registers
nothing, and initial browser activation performs the first apply. Async cleanup,
cleanup failure/recovery and dynamic ownership need explicit later contracts;
this proposal is not approval to implement them all.

The implemented bounded payload form allows additional `i64` or `bool`
expressions after the cleanup handle:

```gsx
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
```

These expressions are evaluated and copied into the owned cleanup frame at
registration time; disposal does not reread live component state. The
source-backed proof is `examples/reactivity/EffectCapturedCleanup.gsx` with
`examples/reactivity/effect-captured-support.goose`. It verifies old i64 and
bool values, reverse cleanup order, equal-trigger suppression, DOM-before-effect
ordering, native SSR inertness and Wasm disposal. Text/record values and
arbitrary closures remain rejected.

## Alternative: returned cleanup block as a Gandr-only exception

```gsx
    effect(topic) { value =>
        let subscription = subscribe(value);
        return { => unsubscribe(subscription); };
    }
```

This resembles Solid2's returned cleanup behavior but adds a special return form
that ordinary Goose forbids. Gandr would still need to lower the capture into an
owned frame; it would not add general runtime closures. It is shorter, but creates
an effect-specific exception to function-value rules. We should choose one form,
not support both for the same job.

## Implemented first slice and remaining scope

The first slice proves a real Goose-owned resource table in
`examples/reactivity/effect-support.goose`, plus cleanup-before-rerun and
cleanup-on-dispose in `examples/reactivity/EffectCleanup.gsx`. Handles are
runtime-only fields and never enter resumable `State`; SSR does not execute or
register effects. Apply remains post-DOM and untracked.

General library imports, text/record or arbitrary captures, async
cleanup, cleanup failure/recovery, dynamic ownership and broader Solid2
conformance remain separate work. Focused native/Wasm/browser checks should
verify helper order and disposal; defer the broad edge matrix and full suite.

Multiple explicit helper-local/cleanup pairs are now implemented. Each effect
owns the statically declared number of scalar handles outside resumable State;
the compiler uses a global registry and per-effect span rather than a fixed
four-registration limit. Changed apply and disposal release registrations in
reverse order; equal staged writes retain them. The canonical EffectCleanup
source and its native/Wasm/browser checks exercise two resources and Keep count.
