---
title: "RequestContext / Gandr Reference"
description: "A server-only typed parameter supplied by generated action dispatch."
eyebrow: "REFERENCE"
---

# RequestContext

Declare a trusted request dependency without accepting identity from the browser.

## Authoring

In the bounded `--actions` and server-function `--async-view` profiles, a
server action or async read may declare `context: RequestContext` as its first
parameter. The browser omits that parameter when
calling the action. Generated native dispatch supplies it; the ordinary RPC
argument decoder still rejects extra client-supplied values.

The [working authenticated application](../../examples/auth_app/AuthApp.gsx) uses the
context directly for its protected action. The read definitions below demonstrate
the same first-parameter convention for asynchronous work.

The context transport is a core primitive. The [auth extension](../extensions/auth/index.md)
supplies one native identity adapter; applications may supply another.

## Fields and authority

`context.authenticated` is a boolean. `context.user_id` is an integer; zero means
anonymous in this host profile. These projections use the request's native auth
adapter and authoritative cookie lookup. A displayed client user id does not
authorize a backend operation. Authentication identifies a caller; application
permission checks remain the server function's responsibility.

Context is private input. It cannot be a function result, a browser parameter or
a public RPC argument. The parameter is supported only in the server input and as the first parameter. It consumes one of the native function's
the implicit context position; other supported arguments retain their ordinary
integer, boolean or bounded-string codecs.

## Request lifetime

Each native async program retains its own request handle across suspension.
Context projections resolve through that handle rather than an ambient mutable
current-request variable. Native admission checks the live request and local
origin policy before protected code runs. Requests and cancelled programs retain
their existing owned completion rules.

This remains a bounded native host integration, not a permission framework or
production deployment profile. Login providers
still use the auth package's transport adapter. Broader context integration is
[request-context integration](../design/release-plan.md); production policy and durable stores remain [durable authentication](../design/release-plan.md).


## Async reads and SSR

The [authenticated read example](../../examples/auth_reads/AuthReads.gsx) uses these actual
server definitions. Callers write `loadViewer(value)`; they never supply the first
context argument, including when one server function calls another.

<!-- gandr:example {"ref":"ExampleAuthenticatedReadsFile2Source"} -->
```gsx
extern async fn pause(value: i64) -> i64;

server async fn currentUser(context: RequestContext) -> i64 {
    return context.user_id;
}

server async fn loadViewer(context: RequestContext, value: i64) -> i64 {
    let settled = pause(value);
    if context.authenticated { return context.user_id + settled; }
    return 0;
}

server async fn wrappedViewer(value: i64) -> i64 {
    return loadViewer(value);
}
```
<!-- /gandr:example -->

Shared async wrappers retain the same program context during native calls.
Browser wrappers send only declared public arguments; native dispatch obtains a
new trusted request handle from the current RPC. Context-dependent transitive
server callers receive the same host admission check even if their own signature
has no context parameter.

The native SSR host validates the request, sets no-store, and calls the generated
owner's `begin(now, requestHandle)`. Only public signal values enter the resumable
image. Browser restore starts no reads; later refreshes use the current cookie.
Reload after signing in or out: automatic cross-tab identity changes are not
implemented. Permissions remain explicit server application decisions.
