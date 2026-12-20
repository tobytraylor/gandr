# Release notes

Changes awaiting the next release belong under **Unreleased**. Each published
version keeps its dated entry here; GitHub release notes use that same entry.

## Unreleased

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
