# Repository layout

Gandr is a source monorepo with named core packages, replaceable first-party
extensions and a website application that uses them. Goose package/module
boundaries, namespaces and target-specific dependencies remain explicit.

```text
packages/
  compiler/        GSX compiler, lowering, emitters and native language server
  cli/             developer command, scaffolding and native process support
  runtime/         tasks, streams, output and collection runtime modules
  server/          generic native transport and application hosts
  browser/         Wasm bridges and browser host capabilities
  routing/         path/query helpers and pinned URL dependency
  highlight/       reusable source highlighting
  formatting/      Goose-written GSX and CSS formatters
extensions/
  auth/            native sessions, providers and request adapters
  db/              schema/query generation and SQLite adapters
  i18n/            typed message generation and locale helpers
  ui/              GSX/CSS UI primitives
  search/          static index/query library
  prompts/         native terminal questions
website/           routes, layouts, components, assets and website build assembly
examples/          runnable language examples and complete application samples
tests/             cross-package native, Wasm, browser and source-fidelity checks
tools/             contributor tools; evidence helpers live in verification/
scripts/           contributor bootstrap, build, test and packaging entry points
bindings/          pinned WebIDL inputs, selection policies and binding examples
docs/              canonical Learn/Reference/extension Markdown and design notes
website/benchmarks/ saved-result policy, methodology and GSX presentation
                   (execution lives in the separate benchmark fork)
editors/           editor integrations
config/            checked-in local port allocation
build/             generated binaries, assets, tool bundles and temporary fixtures
results/           immutable evidence, screenshots and historical run manifests
```

The optional batteries are first-party source packages. Applications select
what they use; directory grouping does not add a runtime plugin engine, registry,
new manifest language or automatic dependency solver. The framework's compiler
and ABI-coupled runtime do not become independently versioned products merely
because they have distinct folders. Package-local examples/conformance programs
remain with their owners; root `tests/` covers integration between packages.

`packages/cli/ftlc/gandr/` owns the optional Gandr adapter to FTLC-Goose:
the embedding-entry transform, framework/native source-bundle recipe and
Gandr-specific build/check orchestration. It derives the compiler entry from
`packages/compiler/gsxc.goose`; it does not maintain another compiler tree.
The separate FTLC-Goose project owns the reusable Goose/C/FTLC pipeline and
embedding API. Generated adapter C, resources, objects and executables belong
under `build/ftlc/`. This experimental backend does not replace the default
Gandr toolchain.

`build/packages/<name>` remains a generated output convention, including for
extensions whose authored source now lives in `extensions/<name>`. Generated
outputs are never authoring sources. `results/` preserves archived byte hashes
and original source paths; historical metadata must not be rewritten to match
the new layout. The old temporary layout backup, if retained outside the repo,
is migration data rather than another source tree.

## Website and consumer applications

`website/host/reactor.goose` composes this repository's examples, extensions,
routes and downloads with generic native transport. Its adjacent `.build`
sidecar declares the native C dependencies. `website/build.py` builds the
application, and `website/buildtools/` owns site navigation, page assembly,
benchmark presentation and download generation. Root compatibility scripts
retain the established commands. Ordinary consumer applications use generic
hosts under `packages/server`; they do not import the Gandr website or demos.
See [the application boundary](website-boundary.md).

Website routes are authored under `website/routes`. Standalone articles under
`docs/learn`, `docs/reference` and `docs/extensions` are explicit external content
inputs rendered through GSX files in `website/layouts`. Example source comes
from its real owning file. Generated Code/Preview/Output components and page
Wasm live under `build/`, with provenance and exact public Source snapshots.

`packages/cli/gandr.goose` owns consumer project commands, while
`tools/site_build.goose` builds external filesystem-site projects through the
shared route generator. `packages/server/site_application.goose` is their generic
native host/static renderer. A project's executable `build.goose` selects its
build; generated artifacts live in its `build/gandr` directory and static export
in `build/gandr/static`. The complete source-backed sample is
[examples/apps/filesystem-site](../../examples/apps/filesystem-site).

## Development commands

From the repository root:

```sh
bash scripts/install-toolchain.sh
make build BOOTSTRAP_EXAMPLES=1
make run
```

`BOOTSTRAP_EXAMPLES=1` permits the initial local preview without claiming fresh
per-example browser receipts. Strict publication checks remain separate. Node is required by the embedded-example verification currently invoked by the
website build. npm and Playwright are browser/editor test tooling; they do not
host the native server. Installed consumer commands do not
require Python or Node. Source builds need the supported Goose/C toolchain and
native dependencies for the selected host.

Use only the5575–5599 range in [config/ports.json](../../config/ports.json).
Generated Goose configuration remains under `build/config`. The canonical
website uses5575;5590 is reserved for temporary previews. Layout work does not
initialize the root Git repository or publish anything externally.

## Migration qualification and history

The named-package migration passed isolated and canonical qualification:
compiler/LSP/formatting, route/query, dependency pins, native/Wasm builds,
external installed applications, extension guides and exact browser Source
publication. The source-only changes are promoted; generated worktree artifacts
were rebuilt rather than copied. See [the exact move map](package-migration-plan.md)
and the current checkpoint for evidence. This increment did not run the full
regression suite or precision benchmarks.

An earlier source-layout pass passed its documented root/editor/binding and
collection checks; that archived report remains unchanged at
[results/layout-migration/summary.json](../../results/layout-migration/summary.json).
Broader managed package/build integration remains separate work in
[build-integrations.md](build-integrations.md).
