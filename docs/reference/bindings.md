---
title: "let / var / Gandr"
description: "Ordinary bindings are distinct from reactive declarations."
eyebrow: "LANGUAGE REFERENCE"
---

# let / var

Ordinary bindings are distinct from reactive declarations.

## let
A let binding cannot be reassigned. In an async function, a let initialized from async work denotes one eventual result. Pending readiness becoming a completed result is not reassignment. Independent reached initializers can overlap.

## var
A var binding can be reassigned in ordinary Goose. It does not by itself notify reactive dependents. Mutable locals are not currently accepted by the separate bounded async-function profile.

## Object contents
A non-reassignable binding does not make all referenced or contained fields deeply immutable. Use the documented reactive update mechanism for the chosen compiler profile rather than assuming field writes create notifications.

## Related examples
See [Goose foundations](../learn/goose.md) for compiled values/functions and [async / await](async.md) for eventual bindings. [signal](signal.md) is the reactive declaration.
