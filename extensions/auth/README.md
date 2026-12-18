# Gandr auth — native session foundation

A separate Goose package taking API guidance from
[Better Auth](https://better-auth.com/docs/introduction). This is an independent
implementation, not a Better Auth port, service adapter or wire-compatible SDK.
Native Goose sessions are the foundation; an optional native email/password
provider now verifies local credentials.
The base session module adds no React/TypeScript runtime or native dependency.
The optional [email/password provider](providers/email/README.md) uses libsodium
and libuv for actual credential verification through owned native workers.

## What works

The native [server module](server/auth.goose) has a caller-owned 32-entry
in-memory store, opaque 32-byte tokens from Goose's OS-backed secure randomness,
typed session creation outcomes, lookup, fixed expiry and explicit sign-out.
Zero/unknown/altered tokens do not identify a user. Lookup is read-only; expired
entries can be reclaimed when another session is created. Times are supplied
by trusted server code in seconds. Lifetime is positive and at most seven days.

[The public model](model/session_model.goose) contains User, Session and typed
SignedOut/SignedIn outcomes. Session data contains a user id and timestamps,
not the bearer token. A separate Wasm fixture compiles and executes only this
public model. The native store and tickets belong on the server; package-level
compiler enforcement of all native/browser imports is not implemented here.

## Run the proof

From the repository root with the existing pinned toolchain:

```sh
python3 extensions/auth/build.py
python3 extensions/auth/check.py
```

The first command builds/runs [the actual example](examples/Sessions.goose).
The check covers native lifecycle/token behavior, public-model native/Wasm
parity and representative compile-time failures. Python only orchestrates;
all package behavior is Goose. Generated binaries/reports belong under
build/packages/auth/. The website compiles/runs the same example before showing
its source and asserted stdout. Tokens are never printed in these examples.

## Real native email/password verification

The [provider example](examples/email/EmailPassword.goose) enrolls an ephemeral
local account, verifies its password using libsodium Argon2id, issues a session,
rejects a wrong password and signs out. Run `python3 extensions/auth/check_email.py`
for its nine focused checks. User ids come from the provider, not client input.
This verifies local credentials, not email inbox ownership. Provider storage is
process-memory. The optional local HTTP application below connects this provider
to the reactor; the CLI proof itself starts no HTTP service.

## Identity verification comes first

create_session is a trusted backend operation after a provider has verified the
identity. The sessions-only example explicitly constructs a trusted-identity fixture; it
does not perform a credential check. Never expose session creation as an endpoint
that accepts an arbitrary user id. Public/browser session data is a view, not
proof of authorization: protected server operations must perform session lookup
and permission checks against authoritative server state.

The sessions-only example uses the trusted-identity fixture; the separate
email/password provider performs actual credential verification. The package still has no OAuth/OIDC callback or passkey. The optional
[local application](../../examples/auth_app/README.md) supplies explicit auth
HTTP/cookie/CSRF handling and a GSX/Wasm login UI. Login, signup and logout
remain explicit HTTP adapter operations owned by this package. The B177
protected-action slice can receive a compiler-generated private
`RequestContext` containing a trusted request identity; that value is excluded
from browser/RPC arguments and retained on the request-local async program. It
is currently action-only and does not automatically authenticate arbitrary
server functions or the package's login/signup/logout adapter routes.

## Boundaries of the prototype

The store is process-memory and single-owner/single-threaded; it has no database,
locking, replication, idle refresh, token rotation or production persistence.
Tokens are held in server memory for direct lookup. Persistent token hashing,
key policy and audited comparison/cleanup requirements need further review;
the fixed-width comparison is not an audited constant-time guarantee. OS entropy
failure prevents issuance. No cryptographic primitive is implemented here.

Token parsing returns a typed Valid/Invalid outcome; a failed parse supplies no
previous or partial token. Codecs supply lowercase fixed-length hex encoding,
not cookie parsing,
HTTPS enforcement or a full session protocol. Root-declared Goose imports and
the current workspace/toolchain are prerequisites, not a package installer API.
The app.json file only lists explorer sources.

## Finish-out backlog

- B168: native email/password has a working B171 proof; email/account lifecycle,
  OAuth/OIDC and WebAuthn remain separate increments using maintained primitives.
- B169/B172/B177: local application proof connects cookies, protected requests
  and reactive public state. The action-only generated request context is now
  implemented; non-action server profiles, deployment and richer app
  integration remain open.
- B170: durable bounded async storage, accounts/roles/organizations, rotation,
  rate limits, secret configuration and production review/testing.
- B150: broader hardening after reviewing the working path.

Borrow Better Auth's typed user/session contracts and adapter organization;
use Gandr's existing async signals/boundaries when integrating it rather than
introducing another JavaScript-style hook/resource model.

References: [Better Auth sessions](https://better-auth.com/docs/concepts/session-management),
[typed user/session fields](https://better-auth.com/docs/concepts/typescript),
[security mechanisms](https://better-auth.com/docs/reference/security),
[OWASP session guidance](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html).

With the preview running, `node extensions/auth/tests/site.mjs` checks the three
source tabs, redacted verified output, documentation and backlog links in Chromium
and Firefox. These checks do not authenticate a real identity or certify auth
security. Run `node extensions/auth/tests/site_email.mjs` for the separate
five-tab provider example and its verified enrollment/login output. HTTP
application integration is the next work.
