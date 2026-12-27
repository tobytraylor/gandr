---
title: "let / var / Gandr"
description: "Ordinary bindings are distinct from reactive declarations."
eyebrow: "LANGUAGE REFERENCE"
---

# let / var

Ordinary bindings are distinct from reactive declarations.

## let
A let binding cannot be reassigned. In an async function, a let initialized from async work denotes one eventual result. Pending readiness becoming a completed result is not reassignment. Independent reached initializers can overlap.

Components may annotate an ordinary local with `i64`, `bool`, bounded `string`,
a declared record or an imported nominal enum. For example,
`let initial: i64 = untrack(count)` keeps an intentional initialization snapshot;
the annotation checks its type without subscribing to later changes. A tracked
initializer still requires [`signal`](signal.md), and event writes to the let remain
rejected. Experimental collections do not admit these annotations. See
[typed component bindings](/learn/examples/typed-bindings) for native/O2 evidence.

## var
A `var` binding can be reassigned in ordinary Goose. It does not by itself notify reactive dependents; use [`signal`](signal.md) for component state.

The bounded [`async`](async.md) function profile also supports mutable locals.
Ordinary `=` replaces a value of the same supported type: integer, boolean,
bounded UTF-8 string, nominal fieldless enum or declared record. Integer locals
also support `+=` and `-=`. Mutable record locals support declared field paths;
compound updates are restricted to integer leaves. An async initializer or
replacement of a mutable value requires explicit [`await`](async.md#let-and-await).
Unawaited async expressions cannot read mutable locals: take an
immutable snapshot first or await the operation.

An immutable local copied from the mutable value retains its snapshot across
later replacement and suspension. These frame-local writes do not create
reactive subscriptions. See the actual
[mutable updates](/learn/examples/async-mutable-updates) and
[nominal enum record leaves](/learn/examples/async-mutable-enum-record)
sources, with native/Wasm checks in `tests/async_mutable_updates.py` and
`tests/async_mutable_enum_record.py`. General mutable captures, dynamic paths and
collections remain outside this profile.

## Object contents
A non-reassignable binding does not make all referenced or contained fields deeply immutable. Use the documented reactive update mechanism for the chosen compiler profile rather than assuming field writes create notifications.

## Related examples
See [Goose foundations](../learn/goose.md) for compiled values/functions and [async / await](async.md) for eventual bindings. [signal](signal.md) is the reactive declaration.
