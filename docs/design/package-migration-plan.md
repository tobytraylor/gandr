# Named core packages and optional extensions

December17 accepted layout for B320/B321. The source-only migration is promoted
and rebuilt in the canonical checkout. The complete native/Wasm website build,
external installed-app check/build/export, and Chromium/Firefox publication
checks pass. The current checkpoint records the live preview and evidence.

| Previous owner | Current destination |
|---|---|
| `src/compiler` | `packages/compiler` |
| `tools/gandr*`, scaffolding, prompt adapter and pinned argparse | `packages/cli` |
| `src/runtime` | `packages/runtime`, preserving its task/stream/output/collection subroots |
| `src/server` generic hosting and transport | `packages/server` |
| `src/browser` | `packages/browser` |
| `src/lib/router` | `packages/routing` |
| `src/lib/syntax.goose` | `packages/highlight` |
| GSX and CSS formatters | `packages/formatting` |
| Example evidence and profile plans | contributor `tools/verification` |
| Documentation page navigation | website-private `website/host` |
| `packages/db`, `auth`, `i18n`, `ui`, `prompts`, `search` | `extensions/` with the same directory names |

The highlighter is an independent low-level utility. Formatters and contributor
verification may depend on compiler metadata without making the compiler depend
on those tools. Directory proximity is not itself a Goose import cycle.

Physical ownership does not create a new import language, package registry or
plugin engine. Preserve existing namespaces, ABI, source-package mechanisms,
public commands, URLs and generated `build/` output locations. Update actual
imports, C sidecars, dependency inventories and source provenance together;
vendor bytes and historical `results/` remain unchanged. No `packages/core/`
layer or permanent old-source aliases are required.

The CLI and installed tool bundle must work outside this checkout without
Python or Node. Optional application extensions do not become browser runtime
dependencies just because they share a repository. Documentation will provide
one core learning/reference path and explicit first-party extension sections,
while preserving existing extension guide URLs and current supported scopes.
Broader managed dependency/build integration remains B110; a folder move does
not complete it.

Qualification covered compiler/LSP/formatting, native/Wasm runtime,
installed external applications, extension examples and the website. The
coordinator captures source-only deltas against exact worker baselines,
conflict-checks them and validates the combined candidate before promotion.
There are no worker commits or history synchronization cycles.

Canonical evidence is under `build/overnight-dec17`: the source-only promotion
manifest, complete build log, focused checks, staging/browser reports and fresh
installed-bundle proof. The SDK contains193 files with99 current framework-input
matches. Full regression testing and precision benchmarks were not run for this
layout increment. Historical evidence and pinned dependency bytes are unchanged.
