---
title: "Actions / Gandr reference"
description: "The first event-triggered typed backend mutation contract."
eyebrow: "LANGUAGE REFERENCE"
---

# Server actions

Explicit invocation, owned pending work and confirmed scalar results.

## Server declaration

`server action fn` declares a public mutation in the explicit server input.
Private native capabilities use `extern fn` there; ordinary Goose implements
them in the native support module. A `server async fn` read cannot invoke those
mutation capabilities or start an action through reactive evaluation.

Calls accept zero to four `i64`, `bool` or bounded `string` arguments. Results
are `i64` or `bool`. The browser and native programs use matching generated
schemas; native implementations and their private helpers stay out of Wasm.

## Event assignment

In this profile, an event handler contains one assignment from an action call
to a writable source signal. The result type must match the signal's type.
Arguments use committed values at dispatch. Rendering, signal invalidation and
restoration do not start the action.

The [actual form](../../examples/actions/Component.gsx) and
[Learn player](../learn/building/server-actions.md) show the complete working source.

## Pending state

`isPending(result)` accepts the named source signal written by an action handler.
It reads compiler-owned reactive pending state; it does not start work. The
result signal retains its confirmed value until a successful completion.

Duplicate dispatch for a busy result is ignored. Transport failure clears
pending and keeps the last confirmed value. Cancellation/disposal rejects late
results, while cancellation of a request does not promise backend rollback.
No automatic retry or exactly-once execution guarantee is supplied.

## Profile limits

Compile this first slice with `--actions`, an explicit shared function input,
a server function input and a native support module. It supports one static
component and at most four result targets. Pending action snapshots cannot be
restored; only idle/completed form state is resumable.

Event flush scopes are not supplied in this profile. There is no general async
event body, action-local typed failure UI, rich result
codec, optimistic transaction, automatic read invalidation or auth/database
integration in this slice. It does not close the broader Solid 2 action target.
