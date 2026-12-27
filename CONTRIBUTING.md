# Contributing to Gandr

Gandr is a beta framework. Working features and partial profiles share
this source repository; SDK release notes describe the supported scope.
See the [release plan](docs/design/release-plan.md) and
[capability limits](README.md) before expanding an implementation.

## Find the source

- `packages/`: compiler/LSP, CLI, runtime, native server and browser capabilities.
- `extensions/`: optional, replaceable first-party libraries.
- `website/`: the documentation application, its routes, CSS and build assembly.
- `docs/`: standalone Markdown articles and design records.
- `examples/`, `templates/`, `tests/`: runnable examples, scaffolds and checks.
- `scripts/`, `tools/`: contributor entry points and build/evidence tools.
- `build/`, `.tools/`, `.goose-home/`: ignored outputs and local tools/caches.

The [layout guide](docs/design/repository-layout.md) describes the boundaries.
Do not place website-specific handlers in the reusable server package.

## Local setup

The current contributor target is Linux x86_64. Install Bash, Git, curl, tar,
Python 3, a C compiler with assembler/linker, `pkg-config`, and libuv/SQLite
headers and shared libraries. The website includes the database demonstrations;
SQLite is not required for an application that does not use that extension.
For a custom SQLite installation, set `SQLITE_PREFIX` to its prefix.

The website build currently invokes embedded-example verification with Node.js.
Node does not host the website. npm/Playwright dependencies support browser and
editor tests. Installed Gandr consumer commands do not need Python or Node.

```sh
make setup
npm ci
make build BOOTSTRAP_EXAMPLES=1
make run
```

The local site is at <http://localhost:5575>, with Learn at `/learn` and
Reference at `/reference`. Bootstrap mode refreshes source-linked generated documentation for the current
checkout and permits a first preview without claiming fresh browser receipts.
Generated Goose import paths can cause local Markdown changes. Strict publication needs matching verified
example evidence. See [installation](docs/learn/installation.md) for using the
SDK instead of building this repository.

## Website development

After local setup, use `make dev` to prepare the website once and watch it on
port 5575. Stop a previous website listener first. Change the port with
`make dev ARGS="--port 5590"` when keeping an existing preview running.

Ordinary route and Markdown prose edits rebuild affected pages, then reload the
browser. CSS edits replace stylesheets while keeping the current page state.
Shared components/layouts can rebuild many dependent pages. Changes to code
fences, executable examples, compiler/runtime or other build inputs use the full
preparation path. Failed builds leave the last published page generation running;
fix the source and save again to retry. Logs and outputs live in
`build/website-dev`. These are development previews without fresh publication
receipt claims; use the normal build and focused checks before publishing.

This Python watcher belongs to this repository's website application. Installed
applications use the native `gandr dev` command and its separately documented
supported profiles. See [website watch](docs/design/website-watch.md) for the
pipeline, limits and qualification commands.

## Make and verify a change

Use [AGENTS.md](AGENTS.md) for the project workflow. Check existing Goose
libraries before adding an equivalent implementation. Keep source examples,
standalone documentation and supported behavior consistent. The
[documentation guide](docs/contributing/documentation.md) explains checked
code fences and generated previews.

Use one focused selector per invocation, for example
`npm test -- --typed-signals-only`. Unknown or multiple selectors fail before
running checks; no arguments still selects the full suite.

Run the focused native/Wasm/browser checks for the behavior changed; `make test`
runs the broader suite. Editor checks use `npm ci --prefix editors/vscode` and
`make test-editor`. Install browsers with
`npx playwright install --with-deps chromium firefox` when running browser checks.
Use upstream `scripts/goose format` for first-party Goose and
`scripts/gsxfmt` for GSX. Preserve malformed fixtures, vendored bytes and archived
evidence. Use only the reserved ports in [config/ports.json](config/ports.json).

Historical evidence is immutable. Keep new proof output in `build/` unless an
explicit publication/import is requested. Benchmark execution lives in separate
upstream repositories under the sibling `gandr-benchmarks/` workspace, not in
this source repository. See [evidence retention](docs/design/evidence-retention.md).
## Release notes

Keep user-facing changes in the root [CHANGELOG.md](CHANGELOG.md) under
Unreleased. Before publishing an SDK, move those changes into a dated version
entry and use that exact entry for the GitHub release description. Store SDK
archives and checksums as GitHub release assets rather than in Git history.
See [SDK distribution](docs/design/tool-distribution.md) for the versioned assets
and beta installer channel.
