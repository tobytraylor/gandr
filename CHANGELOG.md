# Release notes

Changes awaiting the next release belong under **Unreleased**. Each published
version keeps its dated entry here; GitHub release notes use that same entry.

## Unreleased

- Standalone async while loops and long count loops yield cooperatively on native/browser scheduler turns; async-view/actions while support remains outside this slice.
- Native resource contracts add non-consuming integer/boolean inspection, with alias-aware liveness and cleanup reporting by resource identity.
- Native LSP cancellation stops active workers and skips cancelled queued requests while preserving other request order; partial-token completion edits retain original UTF-16 positions.
- Callback parameters retain their invocation-entry values across synchronous flushes, including owned text, booleans and records.
- Stale fetch completions are discarded before advancing a replacement scope's scheduler clock.

- Pure returning scalar callback props, including zero-argument and owned UTF-8 projections, retain captured parent signal dependencies without runtime closures.
- Direct and bounded nested scalar record field DOM writes can skip unrelated sibling updates while complete record commits and conservative effects remain intact.
- Saved async loops support bounded integer accumulators, integer/boolean local reassignment and immutable snapshots; explicit awaited mutable initialization and assignment are verified in native code and Wasm.
- Native resource adapters track relative helper closures through incremental build/export, with explicit portable/native role and import-cycle checks.
- Conditional resource operations report the supported direct-declaration form, with checked source locations; conditional ownership remains unsupported.
- An internal native stream wake adapter supports explicitly owned libuv loops, generation-safe timer delivery and cancellation. Automatic HTTP/GSX subscription wiring remains pending.
- Event-only async latest projections can inspect ready replacement results and retained siblings without early publication.
- Bounded nested local async record results now convert into resumable component state, with native-image browser resumption and nested UTF-8 refresh.
- Synchronous native resource contracts check local aliases/consumption and close unused handles; checked host/SSG failures retain healthy serving and last-good output.
- Keyed rows support typed callback forwarding, inherited callback context and row-owned handlers; effect cleanup can retain registration-time integer/boolean arguments.


- Explicitly typed boolean effect-cleanup payloads with the existing cleanup block and reverse disposal lifecycle.

- Named markup-valued Children props, optional empty slots and forwarding with preserved lexical state.
- Typed ancestor context in the synchronous profile, including parent-owned callbacks, nominal enums and reactive scalar/record values; native-to-Wasm state resumption and Unicode updates are verified.
- Transactional bounded list drafts support append, indexed insertion, removal and clear; retained keyed state and stale-generation rejection are verified.
- Saved async count/range and nested loops with bounded suspension, break/continue, cancellation and native/Wasm/JavaScript checks.
- Imported fieldless enums in synchronous records, typed draft assignments and stronger serialized enum/header validation.
- Consolidated Router guides, executable application configuration, checked Markdown-native control-flow previews, sitemap XML and robots metadata.
- Fresh native/Wasm resumption and event checks for the four adaptations of Solid documentation examples, with explicit scope and upstream credit.
- Indexed nested record collection drafts in the synchronous profile, with matching native/Wasm publication, and a bounded leading-edge stream throttle.
- Community page with a Discord invite, linked from the site footer.
- Compiler-owned completion for unfinished HTML/component tags, supported attributes/events and typed component props/callbacks, including unsaved imports. VS Code 0.0.10 adds closing-tag edits and project-local launcher selection.
- Optional application Pixi template with a project-local SDK, explicit version pins and native build dependencies.
- Correct unsigned dependency masks for nested conditional string signals in native and browser Wasm output.
- Expanded Learn/Reference sidebar groups with expand/collapse controls and tighter preview file-list spacing.

- Shared teaching-preview CSS separates text, controls and fields while full sample applications retain their own styling.

- Documentation previews show live program output beneath examples that print, including the initial effect run and subsequent interactions.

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
