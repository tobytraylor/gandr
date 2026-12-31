# Gandr ecosystem integration review

Research review: December 10, 2026. This document asks what a full-stack
Gandr developer preview must provide around the language, rather than proposing
to reproduce the JavaScript ecosystem. The existing [Svelte tooling and add-on
review](svelte-tooling-review.md) is the inventory of the official `sv add`
catalog; this document turns the relevant lessons into integration priorities.
It is not an adoption decision and it is not a claim that every JavaScript
application uses any particular package.

Gandr's constraints are important: Goose-native compilation, Goose-written
compiler tooling, native and browser-Wasm targets, ordinary CSS, one canonical
API where possible, and fast compiler feedback for people and LLMs. A package
that is useful because it is TypeScript code is not automatically useful as a
Gandr dependency. A useful integration may instead be a protocol, a standards
contract, a native driver, a generated binding, a build adapter, or a source
example.

## Standing Goose library discovery and reuse direction

December28 follow-up: the [native server acceleration review](native-server-acceleration.md)
checks Goose JSON/text/Base64/URL/compression overlap against Node's native
processing libraries. Its recommendations are ranked research, not adopted
dependencies or performance claims.

Toby explicitly requests this workflow December 16, 2026: consult both
directories whenever discussing, planning or implementing a capability. Reuse
existing Goose work where it fits, including reconsidering equivalent Gandr
implementations when those areas are revisited.

- [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and its
  [searchable directory](https://carabistouflette.github.io/awesome-goose/).
- [Goose Index](https://github.com/safdafang/goose-index) and its
  [searchable directory](https://safdafang.github.io/goose-index/).

Treat the directories as discovery sources. Review candidate source/API,
compiler pin, license, supported hosts, native dependencies and actual evidence
before choosing reuse, adaptation or a first-party implementation. Record the
reason with the feature. Distinguish the index's build observations from our
own runtime qualification. Use current listings; earlier research is a starting
point, not a permanent inventory.

Consider existing implementations incrementally as related work is picked up;
this direction does not start a wholesale replacement pass. Preserve existing
contracts, provenance and the consumer toolchain requirements. The first
concrete review is [native CLI prompts](cli-prompts.md): terminal/input
libraries exist even though no complete questionnaire API was found.

## Existing Gandr implementations with ecosystem overlap — December16

Initial capability comparison, not a compatibility test or migration decision.
Both directory inventories were consulted, and local source confirms the
Gandr implementations below. Community projects are candidates for reducing
owned infrastructure; none has been adopted by this review.

| Gandr-owned area | Our source | Community candidates | Reuse boundary |
| --- | --- | --- | --- |
| Native HTTP transport, request handling and streaming delivery | packages/server/transport.c, packages/server/application.goose, packages/runtime/output/http.goose | [kaitk/goose-http](https://github.com/kaitk/goose-http) | Evaluate an HTTP-host adapter while preserving generated rendering/RPC, cancellation, disconnect draining and backpressure. Current upstream v0.7.0 requires Goose v2026.6; Gandr remains pinned to v2026.5. The repository website composition is under website/host and is not part of this reusable transport row. |
| SQLite bindings and job admission | extensions/db/sqlite_adapter.c, extensions/db/async, extensions/db/reactor | [kaitk/goose-sqlite](https://github.com/kaitk/goose-sqlite), [jon-edward/goose-sqlite](https://github.com/jon-edward/goose-sqlite) | Existing SQLite packages overlap driver work. The schema-generated typed API and request/task integration are separate responsibilities; compare owned rows, connection lifecycle and cancellation before replacing anything. |
| CLI, project creation, process execution and development polling | packages/cli/gandr.goose, packages/cli/gandr_exec.c, tools/site_build.goose | [Honk](https://github.com/carabistouflette/honk), [goose-process](https://github.com/carabistouflette/goose-process), [goose-watch](https://github.com/carabistouflette/goose-watch), [goose-argparse](https://github.com/carabistouflette/goose-argparse) | Generic process/flag/watcher components may simplify the CLI. Content-verified invalidation, Goose build configuration, generated native/Wasm outputs and state transfer remain Gandr contracts. Honk's project manager is not automatically a replacement for those build stages. |
| Markdown parsing and content handling | packages/compiler/content.goose | [rekanalar/goose-markdown](https://github.com/rekanalar/goose-markdown) | Compare ordinary Markdown coverage. Gandr currently lowers content into its shared GSX AST with typed frontmatter, layouts and executable example directives; an HTML renderer alone does not replace that integration. |
| UTF-8 validation and text operations | packages/runtime/tasks/owned_text.goose, packages/formatting/formatter.goose and related compiler helpers | [goose-text](https://github.com/carabistouflette/goose-text), [rekanalar/goose-unicode](https://github.com/rekanalar/goose-unicode) | Potential reusable primitive layer. Preserve context-specific control-byte restrictions, bounded owned text, serialized-state validation and browser-Wasm compatibility; broader Unicode APIs are not all needed by each caller. |

### Community migration direction and ease ranking

December16 follow-up: Toby requests migration of suitable shared infrastructure
to community implementations so Gandr participates in the Goose ecosystem.
This accepts the migration direction; preserve framework contracts while
qualifying exact upstream libraries and pins. Compiler upgrades and wholesale
replacement of the application build/configuration model are separate choices.
No runtime migration has been performed by this review.

Ease estimate: 1 is easiest, 5 hardest. These are relative engineering ratings,
not measured durations or proof that a dependency is already compatible.

| Order | Migration | Difficulty | Main work |
| --- | --- | --- | --- |
| 1 | UTF-8 primitives to goose-text | 1/5 | Replace narrow validators/decoders while retaining Gandr's length, tail-byte and display rules. Qualify native/Wasm execution and dependency distribution. A const-slice call typechecks with our pinned compiler. |
| 2 | CLI option parsing to goose-argparse | 2/5 | Use the library for flags/values; preserve Gandr command dispatch, diagnostics and Goose configuration. It does not provide subcommands or required-option policy. Module typechecking passed; command behavior is not yet qualified. |
| 3 | Development notifications to goose-watch | 3/5 | Maintain the watched source/import directory set, handle loss/overflow and retain content-hash validation/rescan. The current candidate is Linux-specific and nonrecursive, so events are hints rather than a replacement for dependency correctness. |
| 4 | SQLite driver bindings to a community SQLite package | 3/5 initially, 4/5 with the complete async bridge | Adapt typed generated queries, owned result copies and error handling; preserve worker-thread connection ownership, nonblocking request handling and cancellation/draining. A synchronous demo migration alone does not finish the database integration. |
| 5 | Process execution to goose-process | 4/5 | Convert appropriate shell commands to argv and preserve execution/streaming/error behavior. Upstream currently supervises direct children only; Gandr's build cleanup owns process groups. Preserve that contract through a qualified adapter or prepared upstream extension. |
| 6 | General Markdown handling to goose-markdown | 4/5 | Preserve GSX AST/layout lowering, typed frontmatter, source positions and executable-example directives. The candidate's HTML rendering API does not directly replace compiler-integrated content handling. |
| 7 | HTTP host/transport to goose-http | 5/5 | Preserve request-owned tasks, RPC/auth boundaries, deferred responses, disconnect handling, streaming slots/patches and backpressure. Current upstream requires Goose v2026.6; native/browser compiler compatibility and packaging need qualification first. |

Honk remains a separate 5/5 architectural evaluation if used as the complete
project/build manager. Reusing process, watch and argument packages does not
require adopting its manifest, lockfile or command model. Preserve build.goose
and the current consumer tooling contract unless a broader change is agreed.

Toby's subsequent scope decision authorizes only UTF-8 (B297) and argument
parsing (B298) now. SQLite bindings stay unchanged. Development watching (B301)
and build subprocess execution (B302) join HTTP hosting (B299) and Markdown
parsing (B300) as explicitly deferred post-launch reviews. The ranking above
is historical research, not a queue authorizing those migrations.

Development watching detects source edits and schedules rebuilds; it must retain
dependency discovery, content validation and the last working application when
a build fails. Process execution here means spawning and supervising compiler
and build subprocesses, capturing their output/status and retiring their process
groups. It does not mean replacing the application's async or HTTP event loop.

Any missing shared functionality
can be prepared as an upstream contribution instead of retaining a permanent
private fork. External publication still requires its normal authorization.

Pinned source/API review: build/research/community-migrations. Reviewed
goose-text 2e0081bd24be3f0e913bd709a642e955c43f61cb, goose-argparse
b1f7cfeeacedbfb934d64ab89036129303f73116, goose-process
4cf1f13302ad5b42f3ca94f3c7a829c44b7ee60e and goose-watch
db39c02739bc6e5301e1deedad0caba0e2f11188. initial-typechecks.json records
the two passing typechecks and the preserved initial local-import-path mistake.
No community package was installed into the framework or executed by this pass.

Gandr already reuses libuv, SQLite, libsodium and upstream Goose JSON support.
We did not implement new versions of those engines or cryptographic primitives.
The GSX compiler, reactive graph/publication, async frames, resumable state,
typed RPC schemas and GSX formatter remain framework-specific responsibilities
even if community libraries supply more underlying infrastructure. General
task-DAG libraries and desktop terminal/GUI widgets should not be treated as
equivalent to those mechanisms or to HTML component libraries merely because
their category names overlap.

## Executive recommendation

December29 B335 build-loop pickup: both Awesome Goose and Goose Index list
`kaitk/goose-hash`; inspected v0.0.6 source, C sidecar, CPU dispatch, portable
rounds and MIT/Apache licenses at commit
`96c6a6717f0d6cac1f75a7664d05df5895325f5e`. Reuse it for native CLI/site-build
SHA-256 through a fixed lowercase-hex adapter. The package targets the pinned
Goose v2026.6, compiles its small C sources with the existing compiler, and
requires no system crypto library on the qualified Linux platform. It selects
SHA instructions at runtime, retaining a portable Goose fallback. The complete
runtime source/sidecar and credits are vendored unchanged, with file pins in
`third_party/dependencies.json`; no browser/generated-runtime hashing migration
is included. Actual helper checks compare accelerated and forced-portable
output to Python hashlib and existing Gandr SHA-256 across padding boundaries,
unaligned slices and a1MiB input. The helper still performs full initial/final
content checks, including explicit compiler-change rejection. Recommendation:
reuse this bounded native-tool adapter, rather than replace content checks with
timestamps or add a system crypto dependency. Evidence:
`build/gandr-input-hash/qualification.json`.

For the self-hosted developer preview, work in this order:

1. **One project CLI and check contract (B082/B084/B106).** `gandr new`,
   `build`, `dev`, `fmt`, `check`, `test` and `doctor` should produce stable,
   source-located diagnostics and machine-readable results. Reuse `gsxfmt`,
   executable docs and the existing native/Wasm/browser checks rather than
   adding ESLint, Prettier and a JavaScript language server as competing
   authorities.
2. **Server boundary, sessions and authentication (B016/B083/B027).** Define
   authenticated request context, cookies/session lifecycle, CSRF/origin rules,
   authorization checks and failure handling. Support standards and an
   external identity provider before embedding a TypeScript auth runtime.
3. **A small SQL/database adapter plus migrations (B025/B016).** The first
   complete app needs a real server database. Define a typed query/transaction
   boundary, parameterized SQL, connection ownership, migration discovery and
   secrets configuration; keep the driver server-only.
4. **Forms and boundary validation (B012/B086/B084).** HTML forms should work
   without Wasm where possible, with one shared schema/diagnostic model for
   browser hints and authoritative server validation. Use JSON/standard-schema
   or generated Goose validators at the boundary; do not make Zod a runtime
   dependency.
5. **Typed routing and data loading (B017/B098/B099).** Finish file routes,
   named indexes/groups/layouts, params/search decoding, links/navigation and
   route-scoped loading/error boundaries. TanStack Router is a design reference,
   not a JavaScript dependency.
6. **Accessible, unstyled component primitives (B086/B092/B093).** Supply a
   small Goose component layer for dialog, menu, tabs, form controls and focus
   behavior, backed by WAI-ARIA tests and ordinary CSS. Do not default to
   Tailwind, Sass, CSS-in-JS or a React component runtime.
7. **Static content/search and deployment profiles (B098/B100/B109/B027).**
   Complete Markdown collections/frontmatter and static generation, then add a
   build-time search index and explicit Cloudflare/server-Wasm/native manifests.
   Keep search static and host capability differences visible.

Payments, email, image processing, analytics, observability, i18n and a
component workshop are valuable, but should be adapters or later milestones,
not preview blockers. The current release proposal still requires choosing a
database and auth integration; it does not select one here.

## What the ecosystem is actually showing

### Auth, sessions, OAuth and passkeys

[Better Auth](https://better-auth.com/docs/introduction) is a framework-agnostic
TypeScript authentication/authorization framework with account/session,
rate-limiting, OAuth, organizations, 2FA and plugin features. Its
[OAuth documentation](https://better-auth.com/docs/concepts/oauth) includes
OAuth 2.0 and OpenID Connect, and its [passkey plugin](https://better-auth.com/docs/plugins/passkey)
delegates the cryptographic ceremony to WebAuthn/FIDO2-compatible tooling.

**Recommendation for discussion:** do not port Better Auth or write cryptography. The reusable
contract is HTTP cookies/headers, OAuth/OIDC, WebAuthn, CSRF/origin checks,
session storage and authorization policy. A first adapter could call an
external Better Auth service or another OIDC provider, while a later native
implementation uses audited libraries and the same wire contract. The server
function boundary must never accidentally ship secrets or server-only code to
Wasm. B083 should define session/auth context and security acceptance tests;
B016 supplies the RPC boundary. Better Auth can be a documented integration
example only after those contracts exist.

Primary standards references: [OpenID Connect](https://openid.net/developers/how-connect-works/),
[WebAuthn](https://www.w3.org/TR/webauthn-3/) and the [OWASP Authentication
cheat sheet](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html).

### SQL, data access and migrations

[Drizzle](https://orm.drizzle.team/docs/overview) is a TypeScript SQL-like
data framework with schema, relational/SQL query APIs and opt-in tooling;
its [migration guide](https://orm.drizzle.team/docs/migrations) explicitly
supports database-first or code-first migration workflows. [Prisma's migration
model](https://www.prisma.io/docs/orm/migrations/how-migrations-work) records a
contract, plans changes, reviews generated operations and applies them with
state/signature checks. These are useful workflow references, not portable
Gandr libraries: their query builders, code generation and runtimes are
TypeScript/Node-oriented.

**Recommendation for discussion:** implement a small Goose-native server database boundary
around parameterized SQL, transactions, typed rows and cancellation. Decide
whether migration files are SQL-first or generated from a Goose schema, and
make migration review/apply explicit. A C driver or a separate database
service may be reused behind an adapter; browser Wasm must receive only the
server-function result. Do not force users to install Node or adopt a JS ORM.

### Forms and validation

[Zod](https://zod.dev/) provides TypeScript-first runtime schemas with static
type inference. [Valibot's schema model](https://valibot.dev/guides/schemas/)
is modular, and its integration guide recommends the vendor-neutral
[Standard Schema](https://valibot.dev/guides/integrate-valibot/) interface for
libraries that should accept multiple validators. These are evidence that a
shared runtime validation contract matters at untrusted boundaries, not a
reason to duplicate JavaScript APIs.

**Recommendation for discussion:** Goose types and compiler checks handle trusted internal
values; generated validators handle HTTP/form/JSON boundaries and return
source-located field errors. Consider JSON Schema or Standard Schema as an
interchange format for external tools, but keep the canonical authoring API
Goose-native. B012/B084 should specify coercion, unknown fields, async checks,
error paths and server authority before a form library is declared complete.

### Accessible UI and styling

[Radix Primitives](https://www.radix-ui.com/primitives/docs/overview/introduction)
demonstrates a low-level, unstyled, composable component model. Its
[accessibility guidance](https://www.radix-ui.com/primitives/docs/overview/accessibility)
covers WAI-ARIA semantics, keyboard navigation, screen-reader behavior and
focus management. Stateful components expose data attributes for styling, and
Radix explicitly keeps styling under the application’s control
([styling guide](https://www.radix-ui.com/primitives/docs/guides/styling)).
Svelte's [Bits UI](https://bits-ui.com/) is a comparable headless Svelte
ecosystem reference; shadcn's [component docs](https://ui.shadcn.com/docs)
are a reference for source-owned component customization, not a runtime to
embed.

**Recommendation for discussion:** build a small first-party Goose primitive set only after
the DOM/event and ownership contracts are stable. Treat accessibility behavior
and tests as the reusable asset; implement the output in GSX/Goose and use
ordinary CSS, semantic classes, cascade and tokens. Do not generate long
utility-class strings or add React/Svelte component runtimes. B086/B092/B093
should select the first primitives and their conformance tests.

### Routing, loading and server functions

[TanStack Router](https://tanstack.com/router/latest/docs/overview) combines
file/code routes, nested and pathless layouts, typed navigation, search-param
validation, route context, loaders, parallel data loading and prefetching.
Its [type-safety guide](https://tanstack.com/router/latest/docs/guide/type-safety)
shows why route ancestry and a `from` context are needed for safe params and
search state. Gandr's existing Solid-style named indexes, groups and layout
design already points in this direction.

[Leptos server functions](https://book.leptos.dev/server/25_server_functions.html)
are a particularly relevant Wasm precedent: a server-only function becomes a
server endpoint and a browser stub, with serializable arguments/results and
explicit security caveats. Gandr's B016 server-function slice follows this
general shape while keeping Goose's generated codecs and capability boundaries.
SolidStart remains a high-level inspiration for full-stack Solid behavior; it
does not change the recommendation to keep Gandr's router/compiler native.

**Recommendation for discussion:** finish the route manifest and typed navigation contract,
then add route-scoped load/error/cancellation ownership. Reuse HTTP and the
existing generated RPC machinery; do not expose a second legacy resource API.

### Content, search and static output

[Pagefind](https://pagefind.app/docs/) runs after a static generator and writes
a chunked static search bundle into the generated site; it has no search
server. This directly matches B109's initial static-search direction and the
existing content/SSG work. A native Goose implementation or a pinned binary
adapter can index generated HTML, while a browser component loads only the
needed chunks. It should not become a runtime database or require a server API.

Svelte's official [`sv add`](https://svelte.dev/docs/cli/sv-add) catalog and
the existing [Svelte tooling review](svelte-tooling-review.md) show the wider
pattern: Markdown transforms, image processing, i18n, testing, formatting,
devtools, adapters and Tailwind are installed as composable project changes.
Gandr should retain the useful capability boundaries while using its own
source-backed Markdown/GSX pipeline and build hooks.

### Testing, diagnostics and editor workflow

Official [Playwright guidance](https://playwright.dev/docs/best-practices)
emphasizes locators, traces/reports and running only the needed browsers in CI;
[Vitest](https://vitest.dev/guide/) and [ESLint](https://eslint.org/docs/latest/use/core-concepts/)
are JavaScript-specific unit/lint ecosystems. [Prettier](https://prettier.io/docs/)
is a general formatter. Gandr already has Goose-owned formatting, executable
docs, compiler diagnostics, fixed-port browser tests and a VS Code TextMate
grammar. The missing product is a single `gandr check` contract and structured
diagnostic output, not four overlapping JS tools.

The official Svelte model—[language tools](https://github.com/sveltejs/language-tools)
and [Svelte for VS Code](https://marketplace.visualstudio.com/items?itemName=svelte.svelte-vscode)—
is a useful completeness benchmark for semantic editor support. It is not a
dependency plan. B084/B106 should decide diagnostics codes, JSON output,
formatter ownership, editor protocol scope and agent repair guidance.

## Integration policy

Prefer the following order when a popular package is requested:

1. standards and wire protocols (HTTP, SQL, OIDC, WebAuthn, JSON Schema);
2. a mature native/C library or external service behind a narrow Goose adapter;
3. generated Goose/browser bindings when the browser API is the real boundary;
4. a Gandr-native implementation when the behavior is central and the API can
   remain small and testable;
5. a JavaScript package only for a clearly isolated build/dev tool, never as an
   accidental server or browser runtime dependency.

Every integration proposal should name its target (native, server Wasm,
browser Wasm, build-time, or docs-only), serialization/error contract,
secret/security boundary, versioning policy, reproducible test evidence and
whether it is required for the preview. This avoids turning a list of popular
packages into an unbounded compatibility promise.

## Deferred candidates

After the preview’s core app works, evaluate i18n (Svelte’s Paraglide model is
an interesting compiler/tree-shaking reference), image transforms, email
providers, payments, object storage, background jobs, observability/tracing,
analytics, Storybook-like component workbenches and devtools. They should use
provider protocols or host adapters and should not enlarge the core language.
Cloudflare, server-Wasm and native deployment adapters remain B027 work;
SvelteKit adapters are a reference for the shape of the problem, not a reason
to copy Vite configuration.

## Proposed backlog follow-ups (parent should record, not this document)

- B106: turn this review into a bounded integration policy and compatibility
  matrix; maintain the separate Svelte add-on inventory.
- B084/B082: define one structured diagnostics/check/format/test CLI contract,
  editor adapter and agent-oriented repair output.
- B083/B016: define session/auth context, security checks and an OIDC/WebAuthn
  adapter boundary before selecting Better Auth or another provider.
- B025: choose SQL driver, schema/migration workflow and first database for the
  ToDo reference app; keep ORM compatibility out of the initial promise.
- B012/B086: define shared boundary validation and the first accessible Goose
  primitives with WAI-ARIA/browser evidence.
- B017/B099: complete typed route/search/navigation and route-scoped load/error
  contracts using TanStack/Leptos as design references.
- B109/B100/B098: build static search after generated HTML/Markdown output and
  add content collection metadata without rendering every page.

These are recommendations for discussion and batching. They do not authorize
implementation or package installation.

## Follow-up: c-orm candidate research

Toby requests a dedicated B160 evaluation of
[c-orm](https://github.com/SamuelMarks/c-orm) as a reusable C-facing database
foundation. Its documented async callback path currently has synchronous fallback;
source inspection must establish which operations block and how an adapter would
fit the reactor/worker boundary. This is a research candidate, not an adopted
ORM or a promise to recreate one. Compare binding effort, ownership, query binding,
transactions and migrations with direct SQLite/libpq integration before selecting
an architecture. The Svelte integration discussion and DB/auth priorities remain
proposals pending Toby's decisions.


## Auth follow-up — December 14

Toby chooses Better Auth as the main API reference and native Goose sessions as
the first foundation; login providers are the next decision. Better Auth is a
strong self-hosted TypeScript reference, not a universal winner across every
identity-provider/service category. Its stewardship of Auth.js supports the
assessment of ecosystem momentum
([announcement](https://better-auth.com/blog/authjs-joins-better-auth)). Typed
user/session contracts and backend/provider separation are useful; a TypeScript
runtime or Better Auth useSession client store is not adopted. Integrate through
Gandr's existing async model when that work is implemented.

B167's separate [packages/auth](../../extensions/auth/README.md) proof supplies native
opaque session lifecycle and public model types. Identity is explicitly simulated
before session creation; no sign-in provider, authenticated HTTP/RPC, cookie/CSRF
handling or durable account system is implemented. B168–B170 finish those areas,
while B083 remains open. Reuse maintained credential/OIDC/WebAuthn primitives or
provider services rather than writing cryptography. The first slice uses Goose's
existing OS CSPRNG interface and adds no external dependency.


### December 14 — B171 native credential proof

The optional auth package now verifies actual local email/password credentials
before issuing its existing sessions. Goose owns account and canonical B003 task
logic; libsodium supplies Argon2id through bounded libuv worker glue. This does
not embed Better Auth/TypeScript or establish a hosted login flow. The native
process-memory proof and verified source/output are separate from upcoming HTTP/
cookie/reactive integration (B169), durable storage/security review (B170), and
broader provider/account lifecycle (B168). See
[provider contract](../../extensions/auth/providers/email/README.md).


### December 14 — B172 local authenticated application

The auth package now has an explicit loopback HTTP adapter, a GSX/Wasm form and
a safe per-request SSR session projection. Native password work attaches to the
reactor; scoped HttpOnly cookies select authoritative identity for protected
reads and logout. The application dispatcher reuses generated action codecs;
its private code-generation stubs fail closed. General typed request-context
authoring without this explicit dispatch adapter is B173, not completed here.
Production hosting, durable stores and permission policy remain B170/B169. See
[local contract](auth-http.md).

## Qualified community adoption — December16

B297/B298 are now complete: goose-text supplies the shared UTF-8 validator in
the compiler, formatter and owned-text runtime; goose-argparse supplies public
CLI flags. Both are vendored unchanged at the reviewed pins with licenses and
hashes in [third_party/dependencies.json](../../third_party/dependencies.json).
Generated models use the same UTF-8 bodies; Gandr retains bounded state and
command/argument policy. Installed consumer builds need no new tooling.

Focused native/Wasm/ASan/UBSan, formatter, compiler diagnostics and CLI checks
pass. A relocated bundle with no Python/Node on PATH passes both template
workflows, static export and dependency-byte invalidation; six real
Chromium/Firefox app observations pass. Evidence: build/community-adoption.
This supersedes the earlier review-only status, not its historical ease ratings.
SQLite stays unchanged; B299–B302 remain post-launch reviews. No full-suite,
benchmark or main-site publication claim is made by this adoption.


December17 website-build follow-up (B045/B326/B327): rechecked both community
directories. The include planner reuses Gandr's existing Goose AST/module parser,
SHA-256 and pinned goose-text dependency; it adds no alternative language parser.
The website's bounded child-process orchestration uses Python's standard library.
The earlier source/API review of goose-process remains relevant to B302, but its
direct-child contract does not replace owned process-group cancellation here.
Recommendation: reuse the existing parsing primitives and standard orchestration,
keep the narrow website planner separate, and preserve the deferred community
process migration rather than adding a new runtime dependency.

December17 persistent-prerequisite follow-up: rechecked Awesome Goose and Goose
Index before implementation. Reuse recommendation is the existing
`scripts/gandr_build_cache.py`, extended with explicit checked directory outputs
and a forced-run option, plus standard-library POSIX locking in website-only
orchestration. No promising directory entry supplies the existing Gandr artifact/
source-provenance contracts as a replacement. No new dependency or broad
migration was introduced; goose-process remains the separately deferred B302
review. Native/Wasm generic-cache checks,30 separate-process prerequisite checks
and real website/browser reuse qualify this bounded adaptation.


December17 B096/B325 review: consulted Awesome Goose and Goose Index. Reuse the
existing Goose presentation lexer, compiler-captured source closure, checked
example catalog and repository-relative Markdown link renderer. The source-view
addition extends those contracts rather than introducing another parser or live
filesystem resolver; documentation lint stays website-only contributor tooling.
The prior goose-markdown source/API review remains B300 (post-launch); its HTML
renderer does not replace executable fences, route mapping or this API registry.
No new dependency or broad migration was selected.


December18 shared-build measurement review: consulted Awesome Goose and Goose
Index again. Reuse existing native GANDR_TRACE_BUILD phases, compiled CLI/cache
contracts and standard-library subprocess/monotonic timing in contributor-only
profiling. This introduces no consumer dependency or replacement library; the
separately reviewed community watcher/process APIs remain B301/B302 follow-ups.
Directory listings alone are not treated as API compatibility evidence.

## December18 notification adoption

Both Goose directories were consulted; reviewed pinned goose-watch source
db39c02739bc6e5301e1deedad0caba0e2f11188 supplies open_set/next/close with explicit
loss reporting and Apache-2.0 license. Native C sidecars use Linux inotify/poll,
without external runtime libraries. The current Goose v2026.5 compiler builds
it successfully. Reuse/adapt, preserving Gandr discovery/content verification
and process supervision. See packages/cli/third_party/goose_watch/PATCHES.md for
the sole capacity adaptation and third_party/dependencies.json for shipped
hashes. General platform/process migrations remain separate follow-ups.

## December 19 readable project README

Rechecked Awesome Goose and Goose Index; inspected rekanalar/goose-markdown
v1.1.1 source, render_with/Options API and MIT license. Reuse its unmodified
pure-Goose renderer with tables, heading anchors and escaped raw HTML for the
website README, rendered once at startup. Native compatibility is checked by
tests/readme_render.py. The website-only pinned source/license/hash inventory
lives in website/host/third_party/goose-markdown. It introduces no C or consumer
SDK dependency. Compiler Markdown/layout/executable-fence integration remains
unchanged; the broader B300 replacement review remains deferred.

## December19 GitHub SDK delivery

Consulted Awesome Goose and Goose Index again. Adapt the existing Goose SDK
manager and checksum/manifest protocol; reuse the installed GitHub CLI for
private-release authentication rather than build a token store or GitHub API
client. No new Goose or C dependency is introduced. gh is only needed for
private install/update; HTTPS delivery of public releases and ordinary app
builds keep their existing prerequisites. General process-library migration
remains the separately deferred B302 review.

## December20 — native stream wake adapter review

Rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index's JSON inventory](https://github.com/safdafang/goose-index/blob/main/index.json)
for the B047 native clock bridge. The Index website remained inaccessible through
the research tool; its available JSON inventory dates to December12.

[goose-time](https://github.com/carabistouflette/goose-time#limits) is Apache-2.0,
pure Goose checked time/calendar arithmetic; its API explicitly reads no clocks
and supplies no event-loop wake mechanism. No replacement of the stream clock
or native bridge follows from that package.

[kaitk/goose-http's timer/mail API](https://github.com/kaitk/goose-http/blob/main/docs/api.md#answers-that-wait)
has useful arm/cancel/expire and deferred-response semantics, but its documented
host uses its own io_uring/epoll/kqueue/IOCP loops rather than attaching to Gandr's
existing libuv loop. The repository offers Apache-2.0/MIT licenses; its published
setup targets Goose2026.6 and adds liburing on Linux. It was not built or qualified
as a Gandr dependency in this pass. Retain it for the already-deferred hosting
review, without starting a server migration.

Recommendation: retain the existing Goose stream operators and adapt the current
libuv dependency through a narrow internal wake bridge. No new package is adopted;
timer callbacks must only enqueue events, with ownership, clocks and stream
advancement checked in Goose. This recommendation does not establish production
host integration or close B047.

## December20 — continued compiler integration

Consulted Awesome Goose (including its searchable directory) and Goose Index
(root index.json, generated December12) for the next0.1 compiler work. The
selected saved-loop control flow, nominal record argument conversion and logical
DOM ref ownership are compiler integration tasks. Reuse Gandr's existing task
frames, adopted goose-text validation, and generated browser bindings rather
than adding a competing scheduler, text codec or DOM handle registry. The
directories do not establish a drop-in implementation of these GSX semantics;
no new community dependency or compatibility claim is made in this pass.

## December22 — imported helper body scanning

Rechecked Awesome Goose and Goose Index for the B084/B099 scanner repair.
No replacement lexer was qualified. Adapt the existing pinned Goose-compatible
Gandr token stream: name tokens retain capability checks; only punctuation
tokens affect body depth or terminate at EOF. Quoted data needs no secondary
parser, runtime dependency or new syntax. Existing module and diagnostic
publication paths remain in use.

## December22 — imported text signature guidance

Consulted Awesome Goose's text entries and Goose Index's JSON inventory. The
already adopted goose-text API (`validate_utf8`, `valid_utf8`, `append_utf8`)
remains appropriate for runtime validation; its vendored Apache-2.0 source is
pure Goose without a native dependency and is exercised under the pinned
native/Wasm compilers. It does not define Gandr's imported signature policy.
Reuse that validator and the existing module scanner/help registry; add M001/
M002 guidance rather than another text representation or codec. Native Goose
controls accept borrowed-return and mutable-slice examples, while Gandr's
portable bridge retains its narrower signature contract. No migration or new
community dependency is proposed.

## December22 — imported declaration admission review

Revisited Awesome Goose development tools and Goose Index parsing entries.
No alternative Goose compiler/type checker was qualified. Reuse the current
scanner's per-file namespace metadata for the confirmed repeated-namespace
failure; it needs one condition at a namespace header, no new scan or table.
Pinned Goose rejects repeated namespaces, while Gandr had overwritten the
first declaration. Function overload cases were inspected separately and left
unchanged; this repair does not select a new overload policy.

## December22 — imported helper body block comments

The preceding Awesome Goose/Goose Index review still favors the existing body
scanner, not a second compiler or general parser dependency. Pinned Goose
controls establish ordinary and nested block-comment behavior. Adapt that
trivia handling only inside imported function bodies, with a linear in-place
byte scan and no copied comment buffer. Quoted delimiters retain string-token
semantics, real capability names after comments remain checked, and unfinished
comments report their actual opening delimiter. This is not a new GSX comment
syntax or an imported-signature lexer extension.

## December22 — portable helper import guidance

Rechecked Awesome Goose and Goose Index. Reuse the established relative
closure resolver and canonical transitive helper example rather than adding
a filesystem/package resolver. The M018 call site already has the offending
path token; forwarding that offset supplies honest provenance without another
scan, table or borrowed view. M007/M018 repair guides keep ordinary Goose and
native-adapter restrictions distinct. No new package or import semantics are
introduced; directory listings are not treated as compiler compatibility proof.

## December22 — helper declaration and graph diagnostics

The existing Awesome Goose/Goose Index review favors Gandr's canonical import
closure. Reuse its active/completed dependency lists and existing source-token
positions for M019 rather than another graph engine. A fixed compiler argument
carries a known recursive import edge; unknown direct entry edges retain null
fallback. M015 repair passes declared application values explicitly; it does
not establish a complete purity checker. No runtime task graph or new package
is introduced, and the canonical transitive example remains the native/Wasm
positive control.

## December22 — package identity help

Reuse the existing M020/M022 registry guards and the real resource-contract
role cases. The current directory review does not qualify another package
resolver or capability registry; adding one would duplicate compiler identity
rules. Help mappings and tested guide contexts suffice here. Portable and
resource examples select one role in separate Gandr compilations; Native
Goose root imports remain ordinary backend linkage. No new library, alias
syntax, visibility rule or native/browser capability is introduced.

## Blood ideas and LLM-first release review — December25

The complete source review, Goose alternatives and **ranked, review-only**
candidates now live in [LLM-first release value review and Blood ideas](llm-first-release-review.md).
[B355](../roadmap/B355.md) records the future review of these ideas and the
remaining backlog by LLM authoring value, feedback latency, type safety and
return on effort toward release. Nothing from Blood has been adopted; the
ranked candidates are not implementation authorization or new release gates.

## December26 — imported record annotations

Rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) before extending the
existing annotation path. No library replacement is indicated: Gandr already
registers qualified nominal records for props and values in
`packages/compiler/modules.goose`. Reuse that lookup for signal/let annotations;
no external parser, type checker, representation or dependency is added. This
source integration does not change a third-party API or claim compatibility
from a directory listing.

## December26 — editor metadata reuse

Rechecked both Goose directories for signature help and record/enum editor
feedback. Listed editor adapters delegate to upstream Goose LSP; none supplies
Gandr GSX/async nominal metadata. Keep the existing compiler parser/type registry
and standard LSP JSON support: reuse that metadata for imported helper parameter
hints, declared enum variants and local record outlines. No external type checker,
protocol framework or editor runtime is added.

The later control-flow feedback pass again consulted both directory repositories.
Reuse the existing nominal type formatter and source-expression positions for
`if`, `while` and `for` diagnostics; a separate parser or diagnostics library
would not supply these already-resolved GSX types. No dependency change.

Optional final commas reuse the same expression/parameter parser rather than
introducing another syntax layer. Pinned Goose v2026.6 accepts the corresponding
ordinary declaration and call (`build/dec26-continuous/trailing-comma/goose-check.log`).
No library discovery candidate is a replacement for this compiler grammar rule.

Shared block-comment lexing also reuses existing first-party infrastructure:
pinned Goose accepts ordinary/nested comments; Gandr's formatter/highlighter
already preserve them. The existing source-position lexer and editor trivia
scanner are the adaptation points, with no external parsing dependency. Both
Goose directories were consulted in this source batch; listed editor clients
provide no replacement for these GSX/code-trivia contracts.


December26 checked async division reuses pinned Goose's built-in `/` and `%`,
plus Gandr's existing B003/async_frames failure and cancellation path. The native
stdlib documents truncating `/` and Euclidean `%` separately (`std.rem` provides
truncating remainder). The previously consulted Awesome Goose and Goose Index
lists indicate no replacement for compiler operand readiness and task failure;
no new math or scheduling package is adopted.


Async-local type navigation and declared-function hints likewise reuse the
existing compiler record/function tables and native LSP request path. Both
reviewed Goose directories list editor clients rather than a GSX semantic
provider. Two retained AST type-span fields and ordinary CALL name metadata
avoid a second parser, external type checker or editor-side source model.


Inline enum ownership reuses Gandr's existing server-input split and nominal
private-value guard. Source provenance and a compiler-only ownership bit are
required here; a Goose utility library cannot infer those compilation roles.
The earlier Awesome Goose/Goose Index review therefore still recommends the
existing compiler metadata rather than another export or visibility layer.


December26 follow-up: Goose Index also lists Swan/goose-lsp for agent tooling.
The [ranked review-only note](llm-first-release-review.md#december26--swan-agent-tooling-follow-up-review-only)
distinguishes documented APIs from unavailable implementation/license-source
verification. Compatibility with Gandr and pinned Goose is unverified; defer
adoption, retaining the native compiler LSP rather than importing an indexer stack.


## December26 — readable CLI/build output candidates (review only)

Toby asked whether a Goose terminal-color package could give builds a clearer
Vite-like presentation. Rechecked Awesome Goose and Goose Index, then read the
actual README/API/license sources of both candidates (no adoption or build yet):

- [rekanalar/goose-ansi v1.0.1](https://github.com/rekanalar/goose-ansi/tree/v1.0.1):
  MIT; `bold`, color writers, `color_level_stdout/stderr`, per-stream TTY checks,
  explicit level-zero rendering, stripping/width/wrap and optional OSC8 links.
  `ansi.build` compiles a small `src/term.c` shim with no added native library.
  `capability.goose` implements environment/flag detection including NO_COLOR
  and FORCE_COLOR. Plain color writers emit escapes unconditionally, so Gandr
  must choose plain/level-aware output itself. Its README names v2026.3/v2026.4
  testing and still shows a v1.0.0 import example within the v1.0.1 tag; current
  Gandr v2026.6 compatibility has not been checked.
- [carabistouflette/goose-terminal](https://github.com/carabistouflette/goose-terminal):
  Apache-2.0; pure-Goose `resolve(Facts)`, `line`, `table`, `progress`, `spinner`
  write bounded caller buffers with escaped payload bytes. Terminal facts and
  output belong to the caller; an optional POSIX adapter is separate. Main's
  GOOSE_REVISION is eadca409f68210893f366e60d0c2f0dc29a339be, not a Gandr
  compatibility proof. Its ASCII-escaped rendering is broader/different from
  simply styling existing Unicode diagnostic text.

Initial color-only recommendation: assess goose-ansi first for one CLI-owned presentation layer;
retain stage/elapsed/ready output and source diagnostics, ordinary terminal
scrollback, and plain redirected output. JSON diagnostics and deterministic plan
stdout must bypass styling regardless of forced color. Styling is native CLI
presentation, not an app runtime or browser dependency. If implementation is
picked up, pin source/license and use one compatibility/formatting check plus
plain/NO_COLOR/machine-output cases; no TUI framework or broad test campaign.

Toby then clarified that live in-place updates, progress bars and other terminal
UI behavior matter, not just color. For that goal, prefer assessing goose-terminal:
its `progress` and `spinner` produce bounded redraw frames (CR/erase-line) when
capabilities permit, with plain fallback. Gandr still owns ticks, serialization
and writes; tables/status lines are not a full-screen widget/input framework.
This supersedes the color-only preference above for the current UI goal, but
remains a source/API recommendation, not adoption or pinned-toolchain evidence.

Goose-terminal itself includes ANSI emphasis/success/warning/failure line
styles; it is sufficient as the sole initial build-output package. Goose-ansi
would only be reconsidered for a concrete need such as custom palettes,
hyperlinks or Unicode layout, not added alongside it by default.


## December26 — goose-terminal CLI adoption

Following Toby's explicit instruction, adopted the unmodified pure-Goose core
from goose-terminal v0.1.0-alpha.1, commit
`9f00a40fc1f66520f723c28dab27861924ab181c`. The central dependency manifest records
all shipped file hashes, Apache-2.0 LICENSE and upstream NOTICE. The optional
POSIX package was not imported: the CLI supplies a two-function isatty/width
adapter alongside its output module. No dependency installer/hooks were added.

The output module reuses `resolve`, `line`, `progress` and narrow-width spinner
fallback. CLI-owned phase counters and existing process polling drive updates;
TTY compiler output is captured while child ownership/cancellation stays in the
existing process wrapper. NO_COLOR disables SGR, TERM=dumb/redirected output keep
normal logs, and machine JSON/plan stdout bypass styling. Actual native/Wasm
consumer build, failing-command retention and plain machine modes pass under a
PTY, plus one small renderer probe covers terminal policies. Current Linux/
Goose v2026.6 compatibility is qualified; other platforms and full-screen UI are
not claimed. Sources are included in the distribution recipe without packaging
or replacing the installed SDK in this checkpoint. Evidence:
`build/dec26-continuous/terminal-output/`.

### December30 — generator closeout

Reuse Python's standard `functools.cache` for per-invocation include-path
normalization and the existing `FileDigests` byte/hash reader. Final validation
bypasses path memoization, resolves original spellings and freshly verifies
provenance. The canonical Goose planner remains unchanged. No additional package,
parser or persisted path-authority cache was introduced. Removing the global CSS
from one displayed example narrows its genuine dependency set; runtime styles
remain loaded normally. Focused cache/symlink rejection and real route-selection
checks pass. Evidence: `build/native-build-optimization/include-profile/`.

### December30 — expanded doit adoption

The follow-up retains doit's existing task/dependency/value-saver APIs for example
displays, feature/roadmap data, Source navbar and watch planner/sitemap/include
selection. It consumes the existing generator manifests, documentation receipts,
compiler-bootstrap inventories and include-cache transitive records rather than
introducing a Python Goose parser or a second compiler. Bootstrap example display
semantics remain distinct from strict publication; no verification plans execute
on these watch refreshes. Normal builds retain full original validation.

The actual generators reproduced496 output hashes. Focused declaration, docs and
source-export checks cover warm skips, relevant changes, output repair and helper
directory additions. Matched unchanged372-route generation observed204ms expanded
versus482ms prior warm path, with exported-file reuse on both. This is non-quiet,
source-generation-only evidence, excluding discovery/compilation/browser work:
`build/native-build-optimization/doit-expanded-observation.json`. No extra package
or broad native build-system migration was added.

### December30 — doit documentation-stage adoption

The bounded trial adopts MIT-licensed doit0.37.0 for website-watch documentation
extraction, using its actual `file_dep`, `targets`, `config_changed`,
`ModuleTaskLoader` and `DoitMain` APIs. `website/requirements.txt` pins the universal
wheel and SHA-256; it has no mandatory transitive dependencies on this Python
runtime. `make setup-website` installs wheel data only (no hooks/source builds or
bytecode compilation), and `make dev` selects the isolated environment. No new
dependency enters the native CLI, application SDK or browser runtime.

The task replaces the broad documentation path trigger with registered inputs;
Gandr retains source-generation fences and a pre/post identity guard for the
documented during-task-edit hazard. Actual37-source/44-case extraction observed
258ms unconditional,286ms cold registration and4ms warm skip with identical
snippet bytes/mtime. One real-extractor fixture passes dependency skips, atomic
saves, missing targets, registry removal and concurrent-edit recovery. This is
stage-only, non-quiet evidence. Source exporter copy caching and native dependency
checks remain separate; no general build-system migration is claimed. Evidence:
`build/native-build-optimization/doit-documentation-{proof,observation}.json`.

### December30 — Python dependency tracking alternatives

Reviewed [watchfiles API](https://watchfiles.helpmanual.io/api/watch/),
[watchdog](https://python-watchdog.readthedocs.io/en/stable/quickstart.html), and
[doit dependency APIs](https://pydoit.org/dependencies.html), including doit's
actual `doit/dependency.py`. watchfiles supplies recursive changed-path batches,
filters/debounce and polling fallback through Rust Notify (MIT; binary wheels or
a Rust source build). watchdog supplies observer/event-handler APIs. Existing
Gandr notification delivery already reuses pinned goose-watch, so adding another
watcher alone would not remove stage dependency bookkeeping.

doit (MIT) is the closer candidate for website-only task invalidation: `file_dep`,
`targets`, task ordering and custom `uptodate` checks can replace generic stage
dependency/skip logic. It still needs Gandr's input declarations; source-generation
fences, transformed-copy validation, output repair and last-good publication are
application responsibilities. Its docs explicitly warn about dependency edits
during task execution and define missing targets rather than target-content
validation as an automatic stale condition. Recommendation: evaluate one existing
producer stage against doit before growing custom task-graph machinery; retain
the current notification capability for now. No library was installed, adopted
or timed in that initial review. The subsequent bounded adoption is recorded
above; no broader compiler/build migration is authorized.

### December30 — website producer inventory reuse

Rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index). Reuse the existing pinned
native notification helper and Python producer inventory; this is a local cache
policy change, with no new watcher library, native dependency or package migration.
Directory timestamps trigger entry-name/type comparison; content edits retain the
inventory while membership/import changes retain discovery. Actual source bytes
are checked by export. The follow-up watch-only incremental export adapts the
existing immutable-copy identity pattern with process-local ordinary-source
records and final identity fences; normal exports still read/hash ordinary
files. No additional dependency was needed. The existing source-project fixture
covers both paths; see B335 and website-watch.md.

### December29 — shared application owner and component imports

Rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) for a reusable reactive UI
owner/component-module adapter. No replacement was selected from this review;
package/build tools and caller-driven task schedulers do not supply Gandr's
compiled prop, frame-resumption or generation contracts. Adapt the existing
project-local GSX loader and component owner instead of adding a second module
system. The shared-state project exercises real component imports, callbacks,
SSR ownership and one retained browser instance. This is a bounded two-view
composition proof; grouped filesystem routing remains separate. No dependency
or package license/native-platform surface was added.

### December30 — dirty-file selection over existing doit declarations

Rechecked Awesome Goose and Goose Index; the existing pinned goose-watch and
MIT doit integration remain the reuse choice for this contributor pipeline.
The installed doit0.37.0 `file_dep`, `targets`, `config_changed` and value-saver
APIs continue to own execution/success records. A process-local reverse selection
of their existing input/output sets avoids invoking unrelated declarations, and
output-byte comparison stops propagation. No additional dependency, Goose
language parser or alternative generic scheduler is adopted. Native compiler
and source-integrity contracts remain separate. Focused checks and evidence:
`tests/website_generation_preparation.py`, `tests/website_source_project.py`,
`build/dirty-website-graph/`. Library references:
[Awesome Goose](https://github.com/carabistouflette/awesome-goose),
[Goose Index](https://github.com/safdafang/goose-index),
[doit dependency contracts](https://pydoit.org/dependencies.html).

December30 example-display follow-up reuses the pinned Goose JSON/file APIs,
normal native bootstrap dependency receipt and existing doit/watch adapter.
Generator-recorded read sets replace the parallel Python package/source list;
no new library, source parser or dependency engine is introduced. One invocation
renders the selected displays and reuses checked generated fragments. Actual
source-edit/repair/parity evidence: `build/example-display-nodes/`. The shared
Source-view index remains a host rebuild dependency; timings include that cost.

December30 B335 example-declaration reuse: reconsulted Awesome Goose and Goose
Index (the directory endpoint was unavailable; repository inventory accessible).
This is Python orchestration bookkeeping around existing doit tasks, not a new
Goose scheduling or filesystem capability. Reuse Python Path/JSON and the current
validated native task receipt; no new library or watcher migration is needed.

The December30 B335 three-lane continuation likewise reuses native task receipts,
Python/doit graph projection, existing notifications/hash validation and the
SDK JSON/SHA reader. No additional scheduling, JSON or watcher dependency was
needed; Goose task/watch packages are not adopted for this orchestration change.

## December30 transport-context increment (B366)

Both library directories were revisited; the existing Goose-net/gweb sources
were inspected for loop, send-all and handler ownership. They are not drop-in
adapters for Gandr's task/deadline/cancel and bounded streaming contracts. Keep
libuv/pico and adapt Gandr's context ownership first. Implemented explicit
contexts preserve those libraries and existing buffer/FFI semantics; see
transport-contexts.md. No new library or whole-server migration is adopted.

The subsequent RPC/auth header-policy move reuses the pinned Goose SDK's
ByteSet/find_any and byte-slice search with spans into one bounded owned header
copy. The existing Goose-net/gweb handler/send-all models still do not fit this
event-pump handoff; no alternate HTTP stack or parsing dependency was added.
Pico and C framing validation remain in place. See transport-contexts.md for
the non-reentrant Goose handoff and focused HTTP/browser evidence.

December30 independent-owner follow-up rechecked both directories and
kaitk/goose-http's current README/API examples (the directory endpoint for Goose
Index was unavailable; its repository inventory was accessible). That package
also uses per-worker loops and deferred event handlers; it is a useful design
precedent, and describing all Goose servers as blocking handlers would be
incorrect. Its complete reactor, event protocol, native dependencies and changing
API still require a framework adapter/migration review rather than replacing
Gandr's existing task/RPC/backpressure path during this increment. Reuse the
pinned SDK thread_fn/flat typed queues and Gandr's task/transport modules now;
no new package or kernel backend was added. Sources:
https://github.com/kaitk/goose-http and its http.goose API;
https://github.com/carabistouflette/awesome-goose;
https://github.com/safdafang/goose-index.

December30 B366 Brotli ownership increment keeps the selected MIT Brotli C
implementation and its existing pinned headers/version check. Encoder allocator
opaque contexts already support per-owner accounting; the adapter now uses that
mechanism and per-owner loader references. Awesome Goose/Goose Index and the
previous compression inventory remain the reuse basis: no algorithm port or new
compression dependency is needed for owner isolation. The native decoder oracle
reuses the existing stream-test ctypes path, without a new Python package.
Native owner/stream evidence: build/owner-loops/. The static Brotli source branch
passes a C syntax check; FTLC bundles were not regenerated.

December30 B335 website-efficiency follow-up rechecked Awesome Goose and Goose
Index. The identified costs are orchestration, duplicate hashing and repeated
installed-SDK checks, already covered by Python/doit and Gandr's stage cache,
FileDigests and recipe-input discovery. Reuse those mechanisms; no additional
dependency engine, Goose rewrite or new package is warranted for this pass.

December30 B366 server follow-up rechecked both directory repositories and
kaitk/goose-http's current worker/deferred-handler API. Its per-worker loop,
borrowed request and bounded slow-work lane model is a useful Goose design
reference; adoption would still require Gandr task/RPC/output-lifetime
integration rather than a parser swap. Reuse existing libuv/pico and
goose-compress while reviewing adapter ownership. Libuv's stream API supports
immediate `uv_try_write` and retained asynchronous writes; their different buffer
lifetimes must remain explicit. Sources: https://github.com/kaitk/goose-http and
https://docs.libuv.org/en/v1.x/stream.html. No server-library migration is adopted.

December30 B114/B370 reuse review revisited both directory entrypoints and the
already pinned goose-compress source. Its caller-owned Encoder/reset/write/
finish API supplies build-time gzip; existing prerender policy/renderer hashes,
Goose JSON/SHA-256 and the native copied-output boundary supply cache identity
and delivery. No additional cache engine, compression implementation or package
is needed for the bounded complete-response slice. B370 likewise uses ordinary
Goose growable-buffer clear/reuse in the sequential single-root host; it adds
no allocator, pool or adaptive sizing subsystem. Broader component/data caching
and aggregate worker budgets remain separate work.

December30 B369 keeps the selected libuv/pico transport and existing request
authority/cancellation machinery. The prior directory/API review of Goose HTTP
worker models remains applicable: sequential reuse is an internal lifecycle
change, not grounds to adopt a different parser/server library. The Slipstream
lane used pinned read-only vendor/toolchain inputs with a small editable
transport/fixture snapshot; no new HTTP/runtime dependency was introduced.

December30 B362 rechecked Awesome Goose/Goose Index and libuv's actual
`uv_try_write`/`uv_write` contracts. Reuse the pinned libuv1.48.0 API: immediate
gathered spans stay borrowed only inside the native call, and the unsent suffix
uses the existing owned write/cleanup path. Completion is deferred through an
owner-local intrusive queue to preserve Goose FFI and stream scheduling. No
new socket, iovec, scheduler or allocator library is adopted. Native TCP copy
counters and real short-write/overwrite/disconnect checks qualify this slice;
no throughput, kernel zero-copy or Windows/TLS claim follows.
Source: https://docs.libuv.org/en/v1.x/stream.html#c.uv_try_write.

### December31 — application-worker ingress (B371)

Reused pinned libuv thread-owned loops/async descriptor handoff and existing
Goose worker programs, HTTP policy and goose-compress codecs. Awesome Goose
and Goose Index were consulted for the owner-loop work; no library supplies
Gandr's connection/task authority and provider-sharing contract. Keep the native
broker limited to descriptors and I/O lifecycle; do not replace it with an
unrelated HTTP scheduler or introduce separate per-worker databases. The normal
starter's math helper exposed a goose-compress stdlib-import shadowing issue;
a package-scoped binding to the same gs_log2 symbol is recorded as a local
adaptation with its hash. No codec algorithm or HTTP-library migration.


### December31 — capacity storage and cached Brotli (B370/B114)

Rechecked Awesome Goose and Goose Index before the next server batch. Reuse the
existing native owner/connection map and pinned Brotli adapter instead of a new
HTTP/cache library: native handle lifetime and Gandr request IDs remain in the
existing I/O bridge. The Brotli API already provides a bounded streaming encoder
and owner allocator; the new build-time helper reuses those APIs with a local
owner. Goose-compress remains the gzip encoder. This adds neither a dependency
nor a fragment format; component cache keys and streamed composition stay B034/
B114 work, separate from stored complete-page representations.

### December31 — FTLC-Goose directory overlap check

Read the live Awesome Goose README, choice notes and source inventory, plus all
431 generated Goose Index entries and its compiler/runtime category. Neither
catalog contained FTLC-Goose or a described equivalent integrated Goose/FTLC
native executable. Searches of both repositories' issues/PRs for `ftlc` and
`bundled compiler` returned no matches; this is a bounded discovery result,
not proof that no unlisted project exists.

Important overlap: upstream Goose commit
[1584d400](https://github.com/aardappel/goose/commit/1584d400ff2f77544757ea5d575376915ac51501)
adds explicit `--cc ftlc` discovery of a separate installed executable. Its
toolchain source and command-line documentation do not describe an embedded
FTLC backend or in-memory Goose-to-FTLC handoff. The listed
[Go backend](https://github.com/robtandy/goose.go) emits Go and requires a Go
toolchain; the [faster-build fork](https://github.com/danielborgmann/goose)
splits generated C for incremental external compilation. These are useful
alternatives, not the same packaging/pipeline. Recommend a factual FTLC-Goose
submission distinguishing embedded native compilation from upstream FTLC driver
support, with Linux x86-64/prototype/native-package limits. No submission,
toolchain upgrade or new implementation performed.

### December31 — full-stack reactive framework discovery

Rechecked Awesome Goose and Goose Index for reactive/full-stack/browser-Wasm
frameworks, then read the closest projects' current READMEs and gweb's actual
`cli/component.goose` JavaScript emitter. The closest listed full-stack project
is [josephheinz/gweb](https://github.com/josephheinz/gweb): native Goose server,
file routes, server rendering/fragments, reactive component state/computed values,
child props and shared stores. Its `.gshtml` Goose subset generates browser
JavaScript modules; it is not a Goose-to-Wasm client pipeline. This likely matches
the previously discussed JavaScript-targeting framework.

[aurthurm/goose-web](https://github.com/aurthurm/goose-web) supplies native server
routes/templates/streaming; [Plod](https://github.com/kaitk/plod) and
[Sagada](https://github.com/grepjava/sagada) are server/API frameworks. None of
these inspected candidates documents Gandr's combined native-server and
Goose-compiled browser-Wasm reactive component model. Targeted public discovery
found no equivalent, which is not an exhaustive absence claim. Keep these as
architecture references; no replacement or migration recommended from this
review, and no performance/feature-completeness claims independently tested.

### December31 — SSG/export deployment and callback feedback

Reuse the existing Goose-owned route selection/export, stdlib JSON/SHA-256 and
compiler source-position diagnostics. The directory/framework review above
identified no drop-in provider for Gandr's versioned HTML/state/browser-asset
contract. Record the output inventory at actual writes rather than maintaining
a second dependency list. The optional Cloudflare artifact validator uses Python
standard-library filesystem/hash/CLI facilities alongside existing deployment
tooling; it is not a replacement renderer/build system or runtime dependency.
Use Wrangler's actual Assets configuration/ignore-file behavior, with no new
storage or network package. Callback placement reuses the parser's authored
type position and canonical callback syntax rather than adding a syntax alias.
