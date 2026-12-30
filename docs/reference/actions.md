---
title: "Actions / Gandr reference"
description: "The first event-triggered typed backend mutation contract."
eyebrow: "LANGUAGE REFERENCE"
---

# Server actions

Use an action for a server write that should happen only when explicitly invoked,
such as saving a form. Use a server async function for a reactive read that may
run again when its inputs change.

## Choose the declaration

- **`server action fn` — public write.** The body runs on the server. A supported event handler invokes it through generated typed RPC; rendering or updating a dependency does not invoke it.
- **`server async fn` — public read.** The body runs on the server. An async signal or shared async function can call it; changing a tracked input can start a replacement read. See [server functions](../learn/building/server-functions.md).
- **`extern fn` — private synchronous capability.** This declaration has a signature and a semicolon, with no GSX body. The native support module supplies the implementation. In the action profile, an action can call it, but reactive server reads cannot.
- **`extern async fn` — private asynchronous capability.** The native support adapter describes work for the task runtime to start and complete later. A server async function or action can call it without exposing that capability directly to the browser. See [async functions](async.md#backend-capability-declarations).

The two `server` forms define public operations; the two `extern` forms connect
those operations to backend implementations. An external declaration does not
create an RPC endpoint by itself. These are different roles, rather than four
interchangeable ways to declare the same function.

## Server declaration

Declare the public action in the explicit server input. In the
[preferences example](../learn/building/server-actions.md), `savePreferences` is
the public action and `persistPreferences` is its private synchronous capability.
The implementation of `persistPreferences` is an ordinary Goose function in
`Backend.goose`. It validates the submitted
values, copies them into process memory and returns a revision number.

The call travels from the form's submit handler to the generated POST endpoint,
then into `savePreferences` and its call to `persistPreferences`. Only the typed
endpoint reference and codecs enter browser Wasm; the native implementation stays
on the server. The result comes back to the form's `response` signal.

Calling the action is asynchronous from the browser's perspective. That does
not make its synchronous capability nonblocking or move it onto a worker thread.
The example performs a small in-memory update; do not substitute blocking
database or network work on the HTTP event loop.

A `server async fn` read cannot call these synchronous mutation capabilities or
start an action through reactive evaluation. Keep writes out of read functions:
reads may be repeated. This rule is not a proof that an external driver has no
side effects.

Here, `extern fn` is Gandr's capability declaration in a GSX server input. In
ordinary Goose source, `extern fn` also declares foreign functions such as C
bindings; it does not mean a browser-callable server function there either.

Calls accept a bounded signature-sized sequence of `i64`, `bool` or bounded `string` arguments; generated storage is derived from the declared signature rather than a four-argument authoring limit. Results
are `i64` or `bool`. The browser and native programs use matching generated
schemas; native implementations and their private helpers stay out of Wasm.

## Event assignment

In this profile, an event handler ends with one assignment from an action call
to a writable source signal. The result type must match the signal's type.
Arguments use committed values at dispatch. Rendering, signal invalidation and
restoration do not start the action.

The bounded scalar-prefix extension allows local integer, boolean and bounded owned UTF-8 signal
assignments before that final call.
Arguments are captured before the prefix runs, and prefix writes stay queued
until the ordinary event flush. A busy action rejects the entire handler,
including the prefix. Existing handlers containing only the action assignment
retain their generated behavior.

The [pending-proposal source](/learn/examples/pending-action-proposals) keeps an
editable draft, a captured proposal and a confirmed result separately. It uses
the proposal while pending and the confirmed result after settlement. This
keeps later draft edits independent of a failed request. The prefix cannot call
helpers, preview queued values, invoke callbacks or browser operations, or write
any action result or pending signal. See the
[preparation contract](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B014.md). The
[owned-text proposal example](/learn/examples/action-text-prefix) also checks
that later draft edits preserve the copied proposal and committed request text.

The [actual form](../../examples/actions/Component.gsx) and
[Learn player](../learn/building/server-actions.md) show the complete working source.

Compare the [read example](../../examples/server_functions/Server.gsx): its public
`getScore` function calls the private `lookupNumber` asynchronous capability.
The native adapter in `capabilities.goose` creates
the task request; the runtime completes it when the HTTP response arrives.
Changing the score input can repeat that read. Editing the preferences form
does not save it; submitting the form invokes the action.

## Pending state

`isPending(result)` accepts the named source signal written by an action handler.
It reads compiler-owned reactive pending state; it does not start work. The
result signal retains its confirmed value until a successful completion.

Duplicate dispatch for a busy result is ignored. Transport failure clears
pending and keeps the last confirmed value. Cancellation/disposal rejects late
results, while cancellation of a request does not promise backend rollback.
No automatic retry or exactly-once execution guarantee is supplied.

Private static async-view components have a separate bounded use of the same
`isPending` intrinsic for unrevealed reactive updates. Its direct rendered-query
rules are described under [pending replacements](latest.md#inspect-a-pending-replacement).
An action's pending completion is not a generic first-load or error indicator.

## Profile limits

Compile this first slice with `--actions`, an explicit shared function input,
a server function input and a native support module. It supports one static
component and a bounded number of result targets. Pending action snapshots cannot be
restored; only idle/completed form state is resumable.

Event flush scopes are not supplied in this profile. There is no general async
event body, action-local typed failure UI, rich result
codec, optimistic transaction, automatic read invalidation or auth/database
integration in this slice. It does not close the broader Solid 2 action target.
