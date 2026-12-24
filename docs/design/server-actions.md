# Typed server actions

This document describes the first B016 proof-of-concept direction. A `server
action fn` is an explicitly invoked backend mutation. It is separate from a
rerunnable reactive read (`server async fn`) and is never started while SSR is
rendering or while a component is restored from its image.

```goose
server action fn savePreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
```

The client calls the action only from a submit handler. Its typed result is
assigned to ordinary signal state. `isPending(response)` is compiler-generated
state for the in-flight request. A second submission while that action is busy
is ignored in this first slice.

The example at `examples/actions/` uses an in-memory native backend to validate
the request path. It checks the plan/contact domain values, copies the submitted
text into owned native storage and increments a revision. It intentionally does
not claim database durability, authentication, authorization or transaction
rollback.

The browser receives only the generated typed function reference and codec;
the dispatcher remains native. `Backend.goose` and the private capability do not enter the Wasm
module. Native SSR initializes the form without invoking the mutation. A
successful action returns a positive revision; domain rejection returns a
negative result while leaving stored preferences unchanged. A transport failure
retains the previous response value and clears pending state.

This bounded profile is a foundation for B014 mutation APIs and B016 typed
server functions. B177 adds an explicit first `context: RequestContext` parameter
for trusted native action input; see [request context](auth-http.md). Broader
auth/SSR context, rich error values, database adapters, durable
transactions, optimistic UI, general async event handlers and streaming action
results remain separate work.

## Implemented functional slice

The Goose compiler emits distinct native and browser action owners under
`--actions`. Each of at most four result targets owns one canonical B003 task
program. Argument expressions are materialized and copied before pending writes;
completed results and pending flags commit together through ordinary model writes.
Busy duplicates are ignored until the result is published and cancellation work
has drained. Fresh canonical scope identities reject obsolete completions.

Use `python3 scripts/build-actions.py`, `npm test -- --actions-only`, and
`node tests/actions_browser.mjs` against the local preview. The source-backed
explorer is /examples/server-actions; Learn and Reference are
/docs/building/server-actions and /docs/reference/actions. State is idle on SSR
and restore; no initial action is dispatched. Pending action images reject.

The first profile has one static component, i64/bool results and zero to four
bounded i64/bool/string arguments. It does not compose with reactive async reads,
dynamic children or Loading/Errored/Reveal. Event flush scopes, general async
handler continuations, automatic retries, rich failure UI, shared authentication
and durable database writes remain pending. This is not full Solid 2 action
conformance. See [Solid's server mutation guide](https://docs.solidjs.com/building-apps/server-functions/mutations-and-responses/)
and [migration guidance](https://docs.solidjs.com/migration/from-solid-1/).

## B014 queued scalar preparation

The qualified bounded action step permits ordinary local `i64`/`bool` signal
assignments before one final server-action assignment in the same static submit
handler. The prefix remains queued through the existing model write path; action
arguments are captured from committed state before that prefix. The existing
single busy lane, canonical B003 task/token validation, cancellation drain and
confirmed-result settlement remain authoritative.

Prefix handlers reject setters, refs, callbacks, `update`, `flush`, reset,
calls/resources, `latest`, strings, records, lists and writes to any action
result or pending field. The application owns its visible pending proposal: a
failed result leaves newer draft and confirmed state intact, retry is explicit,
and a successful result does not erase a newer queued draft. Busy duplicates,
stale tokens and late completion after disposal are rejected.

This is not an optimistic graph, automatic rollback, concurrent revision
protocol, backend transaction rollback or read-revalidation API. Those remain a
separate decision gate. Focused evidence is in
`tests/optimistic_action_reconciliation.py` and `.mjs`, with prefix guard
coverage in `tests/optimistic_action_prefix_rejection.py` and logs under
`build/dec23-release/B014/`. The proof uses native and generated Wasm with a
minimal bridge and makes no browser-engine claim.

The conformance Wasm intentionally includes native backend fixture code to test
native/Wasm behavior; it is not the delivery artifact. Only the separate
build/public/server-actions.wasm is served to the browser, with native helper
imports/bodies excluded. Source-plan receipts cover generated programs and real
HTTP/browser observations. Broader hardening remains B150.
