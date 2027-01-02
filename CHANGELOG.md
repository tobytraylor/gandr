# Release notes

Changes awaiting the next release belong under **Unreleased**. Each published
version keeps its dated entry here; GitHub release notes use that same entry.

## Unreleased

Draft for the next 0.1 release. The final version and release date are not yet
assigned. See the [project-root correction](docs/design/sdk-project-root-workflow.md),
[readiness evidence and limits](docs/design/core-0.1-readiness-pack.md), and
[proposed release contents](docs/design/core-0.1-release-contents.md).
The published beta.1 entry below remains historical.

December26 development has a local packaged candidate with focused feature,
example-copy, project-check, offline-guide and actual Chromium/Firefox app
evidence. Candidate identities and per-artifact limits are recorded in
[the release plan](docs/design/release-plan.md#december26-development-batch).
Installed defaults and the website SDK download are unchanged. This batch is
not a fresh full-suite or release-publication pass.

### Core language and async

- Static async views preserve pending upstream work when one event stages an unrelated scalar write and refreshes a downstream signal. The held values publish together when the new results are ready.

- Defined async functions support checked i64 division and Euclidean modulo, with INVALID failure and held-task cancellation for invalid operands. Pure synchronous helpers remain excluded.

- GSX/async code accepts nested block comments with source-located unfinished-comment errors and matching editor trivia handling.

- Ordinary function calls and async/component parameter lists accept an optional trailing comma without changing argument counts or evaluation.

- Integer `*=`, `/=` and `%=` work with queued signal targets, synchronous owner drafts and mutable async scalar/record leaves. Async division/remainder guard invalid operands; await, snapshot and integer-only rules remain.

- Standard `else if` chains work in async functions and pure helpers. Optional annotations check existing async local types without implicit awaits or conversions; branch cancellation and bounds remain unchanged.

- Async signatures use bounded signature-sized argument storage, with nominal enums, owned UTF-8 and supported flat/nested record values in their documented profiles. Imported helper calls retain checked type identity and server-private code boundaries.
- Mutable async locals support same-type scalar, text, enum and record replacement across waits. Integer locals and declared integer record leaves support `+=`, `-=`, `*=`, `/=` and `%=`; copy-on-write replacement preserves immutable snapshots and rolls back failed allocation.
- Saved count/range and while loops support bounded suspension, nesting, break/continue and cancellation. Count/range bounds resolve once, including when the original mutable limit changes later.
- Cooperative continuation turns now have matched standalone, async-view, action and server-owner adapters. Stale/wrong continuation wakes, deadlines and cancellation retain owner authority; this is not general CPU preemption or a fairness guarantee.
- Full signed `i64` literal boundaries work in the qualified GSX, async and static-fallback paths, including the minimum negative value. Oversized positive and negative literal errors retain authored locations.

### Reactivity, values and composition

- Private job-free synchronous Show owners retain shared root state and typed callbacks across two imported views without task Programs. Inline event flush publishes before continuing and rechecks child authority after retirement/disposal; URL routing and general profile selection remain separate.
- Those private synchronous owners also support scalar effects with selected Goose helpers and copied scalar cleanup. Cleanup precedes branch DOM removal, replacement effects run after publication, and native SSR remains inert.
- Static Children compose with those conditional owners: content retains caller bindings while its events expire with the receiving child.

- Existing string/enum signals and immutable component lets accept explicit type annotations, including already-admitted imported nominal records. Typed lets retain snapshot and read-only rules; tracked lets still require `signal`.
- Pure Loading fallback Children and literal text/attribute props can forward through caller-resolved static components, preserving lexical shadowing without runtime slots or captures.
- Static logical refs support checked `focus()`/`blur()`, including one leading ref operation followed by scalar writes in the admitted static handler profile. Deferred focus events and failure/disposal guards remain.

- Event writes remain queued while ordinary reads use committed values; microtask publication, explicit flush and ready/retained async latest projections preserve coherent views. Scalar RPC flush has real native HTTP and Chromium/Firefox evidence.
- Selected conditional dependency masks survive unary/eager operators and lazy logical RHS evaluation. Untracked selectors, live prop/context reads and opaque helper paths retain safe conservative dependencies; general dynamic graphs remain open.
- Callback parameters keep their invocation-entry values across synchronous flushes. Pure returning callbacks, including zero-argument and owned-text projections, retain captured parent dependencies without runtime closures.
- Supported record-field DOM updates can skip unrelated sibling writes while complete record commits and conservative effects remain intact. Bounded list drafts support append, indexed insertion, removal and clear; selected-record projections remain read-only.
- Named markup-valued Children props, optional empty slots and forwarding preserve caller lexical bindings. Typed synchronous ancestor context includes nominal enums and parent-owned callbacks; keyed rows retain their separate typed callback/context/handler slice.
- Bounded computed integer keys and existing integer/UTF-8 keys retain row state across reorder, reject duplicate collisions transactionally and reject stale row events. Nested/runtime-sized async lists remain outside this backend.
- Private static async views support selected scalar/string helper effects and synchronous cleanup. Supported cleanup arguments retain registration-time values and reverse disposal order; richer captures and asynchronous cleanup keep their profile exclusions.
- Controlled number inputs use owned strings, static native constraints and key-only keyboard events in the qualified synchronous/private async-view profiles. Static refs defer focus-event reentry through a bounded FIFO; a supported handler may focus first and then queue pure integer/boolean writes.

### Boundaries, server calls and runtime ownership

- Static Loading/Errored/Reveal combinations retain ready views, scoped failures/retries, independent sibling progress and completed-image resumption. Pure Loading fallback components accept bounded literal scalar props and static Children projection without runtime fallback state.
- Strict generated server codecs support the admitted scalar/UTF-8/flat-record signatures, including a flat-record request/result round trip. Two independent server error scopes have native/Wasm and controlled typed-RPC coverage; nested server error trees and production transport remain open.
- Explicit server actions support queued integer, boolean and bounded-text preparation before one final action call. Arguments capture committed values; busy suppression, failure/retry, newer edits and disposal retain the existing single-owner semantics. Concurrent optimistic transactions and automatic rollback/revalidation are not supplied.
- Internal child-task registries support bounded nested parents, subtree cancellation, join-pinned reclamation and generation-safe reuse. This is not automatic runtime-sized GSX child/task/effect/output ownership.
- Fixed state frames validate length, schema, enum tags and owned text before activation. Malformed, truncated and incompatible frames reject before effects, refs or tasks activate in the checked paths.
- Native resource contracts add typed non-consuming inspection, alias-aware consumption/cleanup and actionable conditional-operation guards. Adapter dependency closures participate in build/export validation. Borrow/transfer and async cleanup remain separate work.
- The bounded stream library adds an explicitly owned native timer wake adapter and leading-edge throttle. Equal events remain events; richer payloads and automatic general HTTP/GSX subscription wiring are not implied.

### Project workflow

- During routed development, the current page stays visible under a dim
  overlay with a spinner while a linked route builds. Cold visits use a dark
  loading screen. Failed builds retain the current page.
- Ordinary Goose helpers can read and update URL query fields through a typed
  record. Field names select the keys, missing keys can use defaults, and
  updates retain unrelated parameters. Route parameter generation and
  URL-backed signals remain open.
- Filesystem plans distinguish native-build rendering from static export. Export runs configuration once and inventories the actual HTML, encoded variants, Wasm and public assets. A static-only Cloudflare example and artifact validator check the delivery boundary without deployment.

- Interactive builds use goose-terminal for stage progress, activity redraw and styled completion. Plain logs, NO_COLOR, JSON checks and deterministic plans retain their separate output behavior; failed commands retain a build log.

- Build configuration is optional for the resumable starter: `gandr build`, `check`, `plan` and `dev` default to `src/App.gsx` and `build/gandr/`. Existing build/legacy configuration remains authoritative. The development guide now explains build configuration and profiles.

### Compiler, diagnostics and editor

- GSX formatting keeps short markup returns on one line and opens returned fragments beside `return`.
- The bounded LSP slice resolves checked scalar signal/immutable-let declarations and same-document reads and direct callback writes by compiler identity, with hover, definition and references; workspace indexing and rename remain out of scope.

- Project JSON checks preserve authored Goose helper file/line/excerpt from recognized native failures. Callback-parameter placement and action literal-zero arithmetic errors retain source guidance; generated/toolchain failures without trusted provenance remain unlocated.

- Editor diagnostics can collect independent scalar-literal prop-type mistakes
  in one pass, including included components. The CLI remains fail-fast.

- Native async-function outlines include source-checked parameter and counted/ranged loop-binding names under their containing function. Parameter and annotated-local declaration names also expose their checked declared types on hover.
- Direct record-typed component props offer nominal field completions with full-token UTF-16 edits in the supported closed-body contexts.
- Component prop declarations appear in outlines and expose their declared type on hover; duplicate header props point at the repeated name.
- Local and imported record type names in component parameter annotations support hover and Go to Definition.
- Nominal enum type annotations in component props and supported function inputs provide declaration-backed hover and Go to Definition.
- Direct receivers of checked record member reads show their nominal record type on hover, without introducing variable definitions or inferred recovery.
- Find References on checked record-field reads distinguishes nominal fields and returns current-document reads with the optional declaration.

- Unsupported bounded-string/list property errors point to the authored member name and explain the existing `.len` rule.

- Typechecked local/imported record member reads support exact field hover and definition in default GSX and standalone async analysis, reusing compiler-resolved nominal identities. Local record and field declarations also start hover/definition queries.

- Shared code rejects enums declared only in server input. Shared enum navigation remains available with server-profile analysis; imported boundaries are unchanged.

- Async local, parameter and return record annotations support exact type hover/definition; complete same-file async/helper calls show real named parameter hints and source-checked references in the native language server.
- Unknown async and component-side async-view calls list eligible declared functions without exposing private server names; unknown component calls no longer report argument-count errors.
- Async operand and conditional diagnostics identify the operator and expected/received types, preserving existing type rules.
- Async and pure-helper condition checks report expected/received types; counted and ranged loop errors point to the offending bound.
- Default GSX conditionals distinguish a non-boolean test from mismatched branches and name the actual types.
- Conditional class errors identify the class, expected/received types, and the offending array item or expression.
- Boolean attribute type errors name the actual attribute and received type, with locations for quoted literal values as well as expressions.
- Return-valued flush type errors identify the target signal and expected/received types at the final expression.
- Missing-return errors name the function and its declared result type, including nominal and bounded-string results.

- Version-matched offline guidance is embedded in the compiler: `gandr guide` and `gsxc --guide`, including JSON discovery, work without a project or documentation checkout.
- Unsupported direct event member writes explain the writable-owner/draft rule instead of giving ref-method guidance. Tag/prop diagnostics select the actual name after spaces/comments. Unsupported intrinsic attributes retain source locations; `className` errors point to the canonical `class` spelling. Non-callable prop/context reads retain their authored call locations.
- Async declaration, record-initializer and enum-member errors now retain authored names/locations and list valid enum variants. Unknown value names list bounded in-scope bindings, and unreachable async statements identify the statement.
- Draft/update and async mutation errors identify source targets, field paths and expected/received types. Invalid enum indexing reports a source error instead of crashing the compiler; unknown guide topics list valid IDs.
- Record-literal errors identify fields, expected/received types and counts. Unary, binary and conditional type failures retain authored expression locations. Unknown record-field errors name the record, list valid fields and point to the authored member.
- Helper/callback/prop/context errors show expected/received types, signatures or counts at authored locations. `gandr check --diagnostics json` exposes compiler records for resumable projects and retains bounded valid-UTF-8 native details.
- Known component-side async signal and pure-helper calls share M023/M024 argument diagnostics, including their own source positions and offline repair links.

- Compiler-owned LSP supports its documented bounded completion, hover, definition/reference and profile-aware analysis paths, including unsaved GSX imports/function inputs. Paired closing-tag references and partial-token edits preserve UTF-16 positions.
- Imported enum types and variants support completion, hover, definition and bounded variant references in the analyzed source closure. Local nominal record/enum name collisions are rejected at the second declaration.
- Local record constructors offer field-name completion with prefix filtering, full-token UTF-16 edits and omission of supplied fields. Authored structs, fields, component signal/let declarations and same-file async functions appear in the document outline. Local record constructors, initializer keys and component record annotations support hover and definition through retained declaration sources.
- Inline enum types and members retain exact declaration origins for hover, definitions, references and same-file outlines. Function outlines include immutable and mutable locals with their function containers. The source VS Code adapter preserves these kinds.
- Imported helper calls provide standard signature help with active-argument types; declared local async enums offer variant completion. Known calls in async function inputs support declared-signature hover and definition.
- Native LSP cancellation stops active workers and skips cancelled queued requests while preserving other request order. Selected imported helper/record navigation and completion use compiler metadata; general workspace indexing and rename remain open.
- Imported type/package/signature restrictions report authored locations, stable repair codes and offline guide paths. Signal-getter and tracked-let repairs now retain exact source locations, including included CRLF/Unicode files.
- Nested conditional dependency masks use unsigned typing in generated native/Wasm code. Imported-body scanning distinguishes quoted/comment data from actual capabilities and checks portable/native roles and cycles.

### SDK and application workflow

- SDK manifests point to the shipped license files for dual-licensed Goose dependencies and retain their pinned notices and credits.

- `gandr check --diagnostics json` also checks filesystem sites, preserving
  authored page/shared-source errors and existing published output. Native
  failures retain their details without fabricated GSX locations.

- `gandr new DEST --from EXAMPLE_DIR` verifies and copies an existing prepared Learn project locally, retaining its SDK pin and execution label without running it or copying caches.
- Ref-enabled resumable SDK applications now serve their matched browser bindings. Builds repair damaged cached assets without rebuilding unchanged native/Wasm output and retire served bindings after the last ref is removed.
- Contributor `plan` and resumable JSON checks avoid unrelated tool preparation; plans name the configured source and actual artifact paths. Selected Learn preparation preserves full curriculum numbering and exact source archives, labels partial batches and prevents full-site publication of them.

- Installed `gandr check/plan/build/dev/export` canonicalizes the selected project directory, matching the contributor launcher. Project-root `gandr build .` now resolves helper imports correctly; relative paths with spaces/metacharacters and actual `gandr dev --watch .` rebuild/reload are qualified. The earlier development SDK remains archived with its known dot-path limitation.

- The SDK now ships compact offline authoring/agent guidance, a profile/limits matrix, editor configuration and compatibility/recovery/reporting instructions. Four shipped reference runners execute real native assertions and matching O2 Wasm probes without consumer Python/Node. The qualified VS Code extension is a separate checksum-listed asset.
- A disposable Ubuntu 24.04 qualification installs the documented native prerequisites, then installs the exact SDK and exercises both starters, export and native HTTP/Wasm delivery without the source checkout. Actual Chromium/Firefox and installed LSP checks remain separate evidence. GitHub private vulnerability reporting is the selected future channel; enablement/verification is required before public publication.

- The relocatable Linux x86_64 SDK contains matched commands, framework/runtime source closure, browser hosts, Goose v2026.6 and Goose-to-Wasm v2026.6-10. Ordinary consumer commands do not require Python or Node.
- Minimal and filesystem-site starters retain native `new`, `doctor`, `check`, `plan`, `build`, `dev`, `export` and installed LSP workflows as applicable. Optional UI and Pixi templates remain explicit choices, not default dependencies.
- Archive/per-file checksums, complete file inventories, VERSION agreement, license entries and symlink guards protect candidate packaging. Side-by-side project pins, explicit upgrade/rollback and failed-update retention preserve existing selections.
- The earlier readiness candidate passes exact local installation, relocated consumer/native/Wasm/editor checks and Chromium/Firefox controls. Installer version-selection tests use synthetic labels over the same candidate; they do not establish compatibility between independently built historical SDKs.
- Existing stage caches retain last-good output on supported failures and invalidate changed native helper closures. Broader incremental compilation and cross-platform SDK qualification remain separate work.

### Documentation and website source changes

- Four attributed Solid documentation adaptations have fresh native/Wasm state, text and class checks; this is selected example coverage, not full Solid conformance or upstream JavaScript execution.
- Router guides cover executable configuration, checked control-flow examples, sitemap/robots metadata and existing routing limits. Learn/Reference summaries now match supported async mutation, argument counts, diagnostics and editor profiles.
- Teaching-preview CSS separates text, controls and fields; print examples show live output. Sidebar groups, preview spacing and community/Discord navigation have been updated.
- These website/source changes are separate from the SDK payload. The SDK ships selected offline diagnostic guides, not the full Learn site, all examples or every optional extension.

### Requirements and known limits

- The current candidate is Linux x86_64. Application builds still need Bash, a C toolchain with assembler/linker, `pkg-config` and libuv development files; selected extensions may add requirements.
- Qualification used the recorded Linux/glibc/GCC/libuv host and headless Chromium/Firefox builds. Other distributions, Safari/WebKit, Windows/macOS and real mobile devices are not qualified by those observations.
- Values, ownership, state and codecs retain explicit bounds. The profiles are not interchangeable feature supersets, and the release does not claim full Solid2 compatibility, production HTTP/auth/database readiness or a comprehensive safety/security audit.
- The candidate archive is checksum-verified and unsigned. The next immutable release version/channel, compatibility/support statement and publication decision remain pending. Existing published releases and installed defaults are unchanged.

## 0.1.0-beta.1 — 2026-12-19

The first installable Gandr beta for Linux x86_64. APIs and supported features
may change; this is an early SDK, not a production-readiness or full-framework
compatibility claim.

### SDK and installation

- Matched Gandr commands, framework sources, Goose v2026.6 and Goose-to-Wasm v2026.6-10 in one relocatable SDK.
- A one-line installer from [GitHub Releases](https://github.com/tobytraylor/gandr/releases), with archive checksums and per-file manifest verification.
- Authenticated GitHub downloads during the private beta; the same release assets support unauthenticated downloads when the repository becomes public.
- Side-by-side SDK versions, project selection through `.gandr-version`, explicit updates and rollback. Updating the default SDK preserves existing project pins.

### Building applications

- Native `new`, `doctor`, `check`, `build`, `export` and `dev --watch` commands, including interactive scaffolding and a filesystem-site starter.
- Native server rendering, generated browser Wasm, filesystem routes, Markdown layouts and static export in the supported application profiles.
- GSX signals, derived values, effects and component composition, with bounded async, server-function and action profiles described in the Reference documentation.
- A GSX formatter and compiler-owned language-server support. Consumer application commands do not require Python or Node.

### Documentation and examples

- Learn and Reference guides, checked code examples with previews, and downloadable application samples.
- Explanations of async dispatch, loading/error/reveal boundaries and server reads versus explicit server writes.
- Current feature listings, saved browser/server benchmark results and a roadmap separating remaining work from implemented capabilities.

### Requirements and limits

- Linux x86_64 only. Building an application still requires Bash, a C compiler with assembler/linker, `pkg-config` and libuv development files.
- Private-beta installation and SDK updates require GitHub CLI authentication and access to the repository. Application builds and servers do not require GitHub CLI.
- Runtime values, async ownership, codecs and rendering profiles retain their documented bounds; production deployment adapters and broader language/framework coverage remain on the roadmap.

See [Installation and SDK versions](https://github.com/tobytraylor/gandr/blob/0.1.0-beta.1/docs/learn/installation.md) and
[Quick start](https://github.com/tobytraylor/gandr/blob/0.1.0-beta.1/docs/learn/quick-start.md) to install and run an application.
