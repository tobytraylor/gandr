# Local authenticated application integration — B169/B177

This first developer-preview profile connects the native email/password package
to the actual Goose/libuv HTTP reactor and a GSX/Wasm application. The scope is
local account enrollment, sign-in, safe public session state, a protected read,
reload/resumption and sign-out. The B177 slice adds a bounded compiler-generated
request context for protected server actions. Completion and observed checks are
recorded in the work checkpoint; this contract alone is not execution evidence.

## Generated protected request context

A protected action may declare a private first parameter:

```goose
server action fn loadProtected(context: RequestContext) -> i64 {
    if context.authenticated { return context.user_id; }
    return 0;
}
```

`RequestContext` is supported in server actions and async server reads in the
`--async-view` server-function profile. Callers omit it, including shared/server
wrappers; generated native call frames inherit the owning request handle.
The compiler removes it from public arity, URLs, manifests and browser payloads.
The native RPC boundary captures the trusted request identity once, validates
the live same-origin request before executing the body, and retains the context
on the request-local async program across suspension. It is not an ambient
process-global value. Anonymous, expired, disconnected or policy-invalid
requests fail closed. Login, signup and logout remain explicit auth-package
adapter routes; they are not represented as generic protected actions.

## Execution and ownership

Password work must run on bounded workers attached to the actual reactor loop.
The owning Goose provider retains canonical B003 task/results and copied input.
HTTP handlers submit and return; they never call the blocking CLI finish/close
helpers. Worker completion wakes the event pump. A disconnected, timed-out or
cancelled request must lose publication authority before a result can enroll an
account or issue a session. Admission is bounded rather than an unlimited queue.

The server derives identity from an opaque session cookie and authoritative
native session lookup. A browser-supplied user id, successful UI state, or an
endpoint identifier cannot authorize an operation. Public state may expose a
user id/session projection; it must never expose the ticket, password hash or
native provider state.

## Local HTTP boundary

The existing server binds loopback HTTP. Auth mutations require POST, a bounded
Content-Length body, an exact allowed local Origin, an explicit request header
and the selected non-simple content type. Cross-origin metadata and duplicate or
malformed sensitive headers/cookies are rejected. No permissive CORS headers are
added. Safe reads do not perform login or mutate account credentials.

Session cookies are host-only with Path=/, HttpOnly and SameSite=Strict. Plain
HTTP uses an explicitly named development cookie; it is not a production HTTPS
or proxy profile. A production profile must require Secure cookies and define
trusted TLS/proxy/origin configuration before being supported. Deletion matches
the original cookie scope. New successful logins issue fresh random tickets;
logout revokes the server session as well as clearing its browser cookie.

Auth responses and personalized SSR must be no-store. Shared page caches must
never contain another visitor's session projection. The first GSX example starts
from an empty password and uses generated signal/action behavior. Resume must
not invoke login; application state remains Goose/Wasm rather than a separate
JavaScript state model.

## Remaining work

General compiler-propagated request context and authenticated server-function/
action declarations, richer typed auth errors, cross-tab/session refresh,
production TLS/proxy hosting, persistent accounts/sessions, email ownership,
recovery, permissions and rate limiting are not implied by this local proof.
B168/B170 and the remainder of B169 track those increments; broader hardening is
B150. Fix known authority, credential-leak and lifecycle bugs in this slice.

References informing the boundary: [OWASP CSRF guidance](https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html)
and [OWASP session management](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html).


B178 adds /auth-reads: request-owned native SSR and typed browser refresh use the
same server reads, including shared wrappers and transitive context-dependent
server functions. SSR hosts validate GET authority and supply context to the
generated owner; `r_no_store(id)` marks the response before completion. Only public
values enter model State. Browser restore does not acquire native context or
refetch; future calls obtain identity from their own RPC request. This does not
automatically refresh every signal when another tab changes identity. Native
owner restore is not a request-transfer API; create a fresh owner per request.
