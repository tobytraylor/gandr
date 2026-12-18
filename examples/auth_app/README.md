# Local authenticated application

Build with python3 scripts/build-auth.py. The reactor build invokes it too.
Run the native preview, then open /auth-app. Enter a local .test account name
and a password of at least 15 Unicode scalar values, create the account, sign
in, load protected data and sign out. No email is sent. Accounts and sessions
are process-memory and disappear on restart.

AuthApp.gsx uses existing compiler-generated actions and signal publication.
Server.gsx declares their typed interfaces. Backend.goose contains fail-closed
code-generation hooks. Protected `loadProtected` uses the compiler-generated
B177 `RequestContext` path: the trusted native request id is hidden from the
browser RPC and retained across async work. The context exposes only `user_id`
and `authenticated` in this slice. Login, signup and logout remain explicit
`extensions/auth/http` adapter routes; they do not use the generic protected action
path.

page.goose.in renders a fresh state image for each request using only the safe
authoritative user id. The password starts empty on SSR; browser resumption
does not sign in. The private ticket remains in a host-only HttpOnly,
SameSite=Strict development cookie. All personalized/auth responses are
no-store. Protected requests check the native session, not client state. Invalid
origin, CSRF marker, dead request or anonymous context is rejected before the
protected server body runs.

Password work runs on bounded libsodium/libuv workers attached to the actual
reactor. Request cancellation loses publication authority before completion.
The server binds loopback HTTP; this is not a production TLS/proxy/cookie profile
or a durable account/permissions system. B168/B169/B170 retain those requirements.
