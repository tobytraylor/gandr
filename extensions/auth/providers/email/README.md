# Native email/password provider — first proof

This optional provider implements real local account enrollment and password
verification before issuing the existing native auth session. It is a single-owner,
process-memory Linux profile, not a hosted login service or production auth.
Email is a normalized local account name; inbox ownership is not verified.

## Native capability

Application/account/task logic is Goose. password_worker.c only supplies an owned
native capability over maintained libsodium password APIs and libuv workers.
It loads libsodium.so.23, checks required symbols/encoded-hash size, initializes
libsodium and explicitly selects Argon2id 1.3 with two passes and 64 MiB per hash.
Libsodium creates the salt and encoded password record and verifies it; no hash,
salt encoding or password-comparison algorithm is implemented by Gandr.

This host uses libsodium 1.0.18 from Ubuntu package
1.0.18-1ubuntu0.24.04.1 and system libuv. The report captures the actual runtime
version/distribution. This is build evidence, not a claim of production review
or universal platform coverage. Runtime requirements are libsodium.so.23, libuv
and the normal native C toolchain/uv headers; no sodium development headers,
TypeScript runtime, Node service or new global installation was required here.

Two global hashing jobs maximum bound expensive work. Each provider admits one
operation at a time, serializing account changes. Native jobs copy input before
returning, cleanse native password buffers using sodium_memzero and retain
cancelled work until its completion callback can safely retire the slot.
Unknown accounts perform a same-policy hash before generic rejection. This is
not a claim of constant-time account-enumeration resistance across the full API.

The CLI package proof uses a standalone libuv loop. The optional local HTTP
adapter attaches the same capability to Gandr's reactor before initialization. service() polls without waiting; finish() and
close() are blocking CLI conveniences and must not become HTTP handlers.
B172 implements that local adapter; broader B169 request-context integration remains.

## Owned task interface

create() returns a provider owning canonical B003 scope/result stores, 32 local
account records and the existing native session store. sign_up_email() and
sign_in_email() return async_tasks::Task<Result>. No password is stored in the
B003 request queue: its request is operation metadata only. The native capability
owns the password copy; private result values own any returned session ticket.

Call service() to advance owner clocks, cancellation and completions. Inspect
read(), then release through the canonical task API, or use finish() in a CLI
program to wait, copy the outcome and release its task. Do not copy live providers
or share them across owning threads. close() cancels and drains native work
before clearing its account/session storage. Late/cancelled results cannot
commit an account or create a session.

Results distinguish Registered, SignedIn, Rejected, InvalidInput,
AccountUnavailable and Unavailable. Infrastructure/task errors remain canonical
B003 outcomes. User ids are assigned internally. Wrong-password and unknown-account
login share Rejected, with no user identity/ticket. Enrollment does not
implicitly sign in. Returned tickets are server-only: a future HTTP adapter
must set cookies and return only the safe public session projection.

The first address profile is case-insensitive ASCII with a 128-byte limit and a
simple conservative syntax check, not full RFC/IDNA mailbox validation.
Passwords must be valid UTF-8, contain at least 15 Unicode scalar values and fit
256 bytes. Bytes are not trimmed or normalized; verification uses exact input.
Full policy/configuration, email delivery/verification, reset/recovery and
provider/account linking remain B168/B170 work.

## Check and inspect

Run python3 extensions/auth/check_email.py from the repository root. The actual
example is ../../examples/email/EmailPassword.goose. Nine focused checks execute
that flow, test owned/mutated inputs, generic rejection, UTF-8, late cancellation,
disposal, global admission/off-thread work and a compiler type rejection. This
is not a full security/conformance campaign or a benchmark.

The website documentation build compiles/runs the same authored example and
shows its source/config/provider files and verified output. No credentials,
hashes or bearer tokens are logged. Public demonstration credentials in the
source are only for the ephemeral example; no account is created outside it.

## Remaining work

B169: real HTTP cookies, origin/CSRF checks, authenticated operations and reactive
session publication. B170: durable async account/session storage, credentials
at rest, rotation/rehash policy, rate limits, email/account lifecycle,
permissions and production dependency/security review. General OAuth/OIDC and
passkeys remain separate provider increments under B168.

References: [libsodium password storage API](https://libsodium.gitbook.io/doc/password_hashing/default_phf),
[public C signatures](https://raw.githubusercontent.com/jedisct1/libsodium/1.0.20-RELEASE/packages/formattingsodium/include/sodium/crypto_pwhash.h),
[OWASP password guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html).
