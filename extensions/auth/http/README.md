# Native authenticated HTTP adapter

This is the first B169 application integration slice. `auth_http.goose` keeps
one server-owned email/password provider and exposes the reserved
`/_gandr/auth/` routes:

| Route | Method | Behavior |
| --- | --- | --- |
| `/_gandr/auth/signup` | POST | accepts two canonical byte-counted UTF-8 strings after `GSXA1\n` and enrolls without signing in |
| `/_gandr/auth/signin` | POST | verifies credentials on the owned native worker and sets `gandr_session` |
| `/_gandr/auth/session` | GET | returns only `signed in` or `signed out` |
| `/_gandr/auth/signout` | POST | revokes the cookie session and clears the cookie |
| `/_gandr/auth/protected` | GET | returns a protected response only after server-side cookie lookup |

The native transport performs host/origin and bounded body checks. Mutating
requests additionally require `X-Gandr-Auth: 1`; the module requires the
transport's `application/octet-stream` content type. Cookies are
`HttpOnly`, `SameSite=Strict`, `Path=/`, and responses are `no-store` with
`Vary: Cookie, Origin` from the transport. Private tickets never enter a
response body or browser module.

`initialize()` must run after the reactor has attached the native transport;
`poll()` runs from the reactor loop, and `closed(id)` cancels a disconnected
request before its result can publish. `shutdown()` is for reactor teardown.
The adapter never calls the provider's blocking `finish()` or `close()` from a
request handler. This is a loopback development profile; production proxy/TLS
trust, durable accounts, rate limits and richer form/JSON codecs remain open.

The module's transport imports are the narrow ABI in `packages/server/transport.c`:
`r_request_method`, `r_request_body`, `r_request_header`, `r_reply_type`,
`r_reply_cookie`, `r_reply_clear_cookie` and `r_request_alive`.

Generated action dispatchers can decode their own GSXA1 payloads and call
`handle_action(id, port, kind, email, password)`: kind 1 enrolls, kind 2 signs
in, kind 3 returns the authoritative user id or `0`, and kind 4 revokes the
cookie. Action results are HTTP 200 scalar values (`-2` enrolled, `-1`
rejected, `0` signed out, positive user id authenticated). `user_id(id)` is
also available for server-rendered views and only consults the verified cookie.

Auth actions require X-GSX-RPC: 1 and an exact Origin matching the allowed
loopback Host/port. The direct API requires X-Gandr-Auth: 1 and the same
origin policy. Headers do not authenticate a user; only a valid private cookie
selects server identity. The development cookie deliberately omits Secure on
plain loopback HTTP; no HTTPS/reverse-proxy deployment profile is implemented.
Personalized /auth-app SSR is also no-store. The public scalar action profile
is an explicit application adapter, not a general request-context compiler API.

Run python3 extensions/auth/tests/http_flow.py and node
extensions/auth/tests/http_browser.mjs against the preview for focused actual
HTTP/browser flow checks. Broader hardening and production policy remain B170.
