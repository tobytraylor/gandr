# Source, license and release provenance

This page records the source-level checks for the 0.1 Initial git snapshot.
It is a release-readiness guide, not a claim that the current prototype is a
production distribution.

## What is original and what is vendored

Gandr source, documentation and configuration are Apache-2.0 unless a file or
directory says otherwise. Pinned Goose libraries are kept beside the package
that imports them so a consumer build can work offline. Their exact upstream
repository, commit, license and file hashes are in
[third_party/dependencies.json](../../third_party/dependencies.json), with
the package locations described in [third_party/README.md](../../third_party/README.md).

The selected Lucide SVGs used by the website have their own upstream revision,
hashes and license in [packages/browser/vendor/lucide/upstream.json](../../packages/browser/vendor/lucide/upstream.json).
The browser vendor directory retains its license file. The generated tool
bundle copies Gandr, Goose, goose-to-wasm and other runtime licenses into its
`licenses/` directory; it does not change their terms. The repository-level
[NOTICE](../../NOTICE) gives the short attribution map.

The `third_party/` manifest covers vendored source. Downloaded contributor
tools under `.tools/` are ignored build inputs: the installer pins release
checksums and validates the checked Goose-net revision before use. They are not
source files to commit in the initial snapshot.

## Source snapshot checks

Before the first Git snapshot, review these paths and keep generated or local
state out of the source set:

```text
build/          generated binaries, route output and temporary fixtures
.tools/         downloaded contributor toolchains
.goose-home/    local Goose cache/home
node_modules/   optional JavaScript test dependencies
results/        immutable historical evidence (retain, do not rewrite)
```

The repository `.gitignore` covers generated/local build state while leaving
source, documentation, examples, tests, pinned dependencies and selected immutable
evidence visible for review. Large batch snapshots have a verified external
archive; see [evidence retention](evidence-retention.md). `make build` and `make run` are the contributor
entry points; the consumer bundle has its own `gandr doctor/new/check/build/dev`
commands. The current supported source build is Linux x64 and requires a C
compiler/linker, Python 3, `pkg-config`, libuv and SQLite development files, Bash, `curl`,
`tar` and Git for the contributor tool bootstrap. The website build invokes embedded-example verification with Node. npm and
Playwright supply browser/editor test dependencies; Node does not host the native
website, and installed consumer commands do not require it.

On a clean checkout, use `make build BOOTSTRAP_EXAMPLES=1` for the first local
preview, then `make run`. This explicit mode forwards to the site generator and
labels example outputs as bootstrap-only; it never fabricates browser receipts.
After the focused example receipts have been produced, ordinary `make build`
is strict and rejects missing, stale or failed publication evidence. The same
site-only preparation is available as `make site BOOTSTRAP_EXAMPLES=1`.

The prototype has partial language and framework coverage. Read the capability
limits in [README.md](../../README.md), the contracts in `docs/design/`, and
the release scope in [release-plan.md](release-plan.md) before treating a
preview example as a general guarantee. No Git initialization, commit, push or
remote publication is performed by these checks.

## Rechecking before publication

1. Run the pinned tool bootstrap and verify its checksums.
2. Run `make check` and the focused source/package provenance checks.
3. Build the site and consumer/tool distribution from source; inspect their
   manifests and copied license files.
4. Verify that documentation and feature claims describe tested slices and
   retain links to upstream Goose and third-party projects.
5. Run the Goose and Gandr formatters after functional source changes settle,
   then repeat the relevant source-fidelity checks.

This checklist does not replace the normal regression suite or authorize a
release; it makes the remaining release decision explicit and reproducible.


## Historical artifact volume

The local results tree is about7.6GiB, including ignored caches and old build
copies. The pre-push review backed it up, checked the archive against the originals,
and narrowed the proposed Git source set from731MiB to about11MiB. Published
statistics and original manifests remain unchanged. See [evidence retention](evidence-retention.md)
for validation scope, external archives and what the checkout deliberately omits.
No history is silently deleted or relabeled as freshly tested.
