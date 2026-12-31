# Native developer distribution

Current decisions: own installer for launch, Goose/Clang-level consumer
prerequisites, no required Python/Node/Make/CMake/Pixi for ordinary apps. Pixi
belongs to contributor setup. A Goose-compatible source SDK is a release-shape
requirement; upstream package-tool execution/install PR is deferred until after
go-live (B201). These are targets with explicit migration work, not a claim the
current Python-based external workflow already satisfies them. Later sections
record the latest decisions and supersede earlier launch-path proposals.

`scripts/package-dist.py` creates the first bounded B082 distribution slice:
`build/dist/`. It packages the already-built `build/reactor`, the files that
the current native host reads at runtime, the browser-persistent ToDo example,
and only the benchmark result files named by the generated benchmark asset
allowlist. A SHA-256 manifest records every packaged file.

From the repository root:

```sh
make build
python3 scripts/package-dist.py
# Or build and package together:
make dist
```

The resulting bundle can be copied elsewhere and launched without the source
checkout as its current working directory:

```sh
cd /some/other/directory
/path/to/gandr/build/dist/run 5575
```

The `run` wrapper changes to the bundle directory before starting the reactor,
because this preview's native Goose host still uses relative asset paths. The
bundle contains a platform-specific executable and therefore still needs a
compatible host `libuv` and SQLite runtimes. It does not yet provide a published package
manager, create-app starter, cross-platform toolchain installer, or native
compiler distribution; those remain the broader B082/B093 work. The separate
[repository developer command](developer-cli.md) supplies toolchain diagnostics.

Pixi, mise, and similar environment managers are candidates for the eventual
toolchain/bootstrap workflow. They should be evaluated separately from this
runtime bundle so that a package-manager decision does not become an implicit
runtime dependency. The current evaluation is deliberately open: Pixi can
pin native/C/Python/libuv inputs with a lock file and provide reproducible
tasks; mise is a lighter task/tool-version option; and uv is primarily a
Python tool manager rather than a complete native-toolchain solution. A thin
future Gandr CLI would still own framework-specific starter, GSX build and
doctor commands while delegating environment installation and generic task
execution. Review the upstream [Pixi workspace](https://pixi.prefix.dev/latest/),
[Pixi lock files](https://pixi.prefix.dev/latest/workspace/lock_file/) and
[Pixi tasks](https://pixi.prefix.dev/latest/workspace/advanced_tasks/),
[mise tasks](https://mise.jdx.dev/tasks/running-tasks.html), and
[uv tools](https://docs.astral.sh/uv/concepts/tools/). Modular's reported
[Magic-to-Pixi migration](https://forum.modular.com/t/migrating-from-magic-to-pixi/1530)
is useful precedent, not a selection decision. Before choosing, verify that
each target OS has the required pinned Goose/C/libuv binaries and that clean
machine installation works. No package manager is installed or required by
this slice.

## Managed versions and upgrades: proposed direction

Toby requests a fast install/update workflow that can manage a Git checkout or
release tags without making application authors run Git commands. For early
development, a managed source installation can fetch available tags and select
an explicit version. A project should pin its chosen Gandr version, with an
explicit upgrade and retained prior version for rollback. A development channel
should be separately selected. Prebuilt release bundles could later avoid
rebuilding the compiler for ordinary installations. Exact commands, pin/config
spelling, distribution channel and source-versus-binary default remain design
work under B082; the current repository-local CLI does not implement upgrades.
This discussion does not initialize Git, alter current Git metadata or publish
a package/release.

## Accepted installer/library boundary

Toby accepts our own installer/global Gandr command with project-pinned Gandr
and toolchain versions managed behind it. Reuse Goose fetching/pins for source
runtime libraries and extensions; do not try to turn package imports into a
global executable installer. Supply required Goose tooling through the Gandr
distribution rather than require a separate user installation. Exact installer/
version-manager commands remain unimplemented design; existing prototype
installers are not proof of the full workflow.

## On-demand tool execution refinement — discussion

Toby clarifies the desired experience is npx/pnpm-dlx-style resolve/cache/run
through Goose, not necessarily permanent global executable installation. Proposed
upstream feature: execute a named package tool entry at a pinned repository ref,
cache the build by resolved source/toolchain/target identity, and forward arguments.
A separate install command could later expose a global shim as convenience.
`goose exec ...` is illustrative proposed syntax, not a current Goose command.
No upstream issue/message has been sent or authorized by this discussion.

Recommendation now favors upstream package-tool execution as a primary path,
with Gandr bootstrap/installer as fallback and Wasm-toolchain provisioning. The
user has not approved a particular CLI/schema or implementation. A local Goose
runner importing a Gandr CLI library could prototype reuse of existing fetch
semantics, but is not zero-file remote execution. Do not claim the current
Goose CLI provides this. The earlier accepted installer/library split remains
recorded; on-demand execution is the newly requested alternative to evaluate.

## Current decision: own installer at launch; upstream PR afterwards

Toby decides to ship Gandr through its own installer because the desired Goose
package-tool execution/install experience is not available out of the box.
After go-live, prepare an upstream Goose PR for the support Gandr needs to be
distributed/invoked through Goose package management. B201 tracks this explicitly
deferred post-launch action. It is not a launch prerequisite and does not
authorize sending an upstream message/PR during current implementation.

Retain useful runtime/build-library package boundaries and a working standalone
installer. The exact upstream interface and binary/source cache/provisioning
contract remain future discussion; illustrative goose exec/install commands in
earlier notes are proposals only. This decision supersedes treating upstream
package-tool execution as the preferred launch path.

## Goose-compatible source SDK and tool layout

Toby requests making our installation resemble the future Goose package-tool
distribution as closely as practical, including source/non-binary payloads.
Proposed release shape: importable source-package roots plus explicit tool-source
entry points, matching prebuilt executables and pinned native/Wasm toolchains.
Exact directory names remain proposals. Keep one canonical monorepo authoring
source and generate release views rather than duplicate hand-maintained code.

Prepare valid Goose package entries, then reuse Goose fetching where possible
for library source packages. Our installer still provisions executable tools and
Wasm dependencies. A later upstream installer can consume the same package/tool
entries. Avoid relying on private Goose cache paths as a public integration API.
Verify import boundaries, C/.build ownership, assets/source lookup, relocation
and version matching before claiming compatibility. Current packaging does not
yet provide this source SDK; record it as B082/B099/B110 implementation work.
B201 remains explicitly post-go-live, without blocking our own installer.

## Consumer toolchain boundary: Goose without Python/Node

Toby clarifies the desired shipped developer experience: compiler/build tools,
configuration and library implementation should use Goose/GSX; Python can remain
for contributor-only repository/website orchestration. The consumer target is
no Python or Node requirement to create/build/run a Gandr application. Earlier
external starters called Python build/cache/bootstrap helpers. The installed
native SDK now owns the user-facing command path; contributor packaging
and verification still use Python. The unused legacy builder was removed on
December30 after a caller audit; its active contributor cache helper remains.

The payload also necessarily includes prebuilt tools, ordinary CSS/assets,
Goose native/Wasm toolchains, browser host JavaScript and native C dependencies/
adapters as applicable. These can be bundled/generated internals; source library
packages are primarily Goose/GSX, not a promise that every shipped byte is a
Goose or GSX source file. Preserve the canonical ordinary CSS authoring choice.

B082/B110 must move consumer orchestration/bootstrap/check/dev/config paths
into Goose tooling, with explicit host process/filesystem capabilities and
real clean-machine verification. Optional C-library development requirements
remain target/package-specific. Do not silently reclassify a Python-dependent
consumer command as contributor-only or claim that packaging it removes the
Python dependency. Keep this migration separate from active B200 route layouts.

## Accepted minimum consumer prerequisites

Toby agrees to the source/assets/native-dependency distinctions and clarifies
the goal: ordinary Gandr consumers should need no extra development tooling
beyond what is expected for Goose/Clang-class development. Ship/manage the
Gandr/native Goose/Wasm tools; retain the normal C compiler/platform SDK boundary.
Python, Node/npm, Make and CMake are not mandatory additions to the default app
workflow. Framework native dependencies should be supplied/managed where
practical; an explicitly selected native package can have documented extra
requirements. Do not infer those package exceptions make extra tools default.

Use this as an acceptance criterion for the consumer-tooling migration, with
clean-environment proof. Current scripts/doctor still list broader prerequisites
and must not be presented as already satisfying this target.

## Accepted Pixi boundary

Toby confirms Pixi is for Gandr contributors building/testing the framework and
its repository dependencies. It is not a prerequisite for application developers
using Gandr. Keep contributor setup separate from consumer installer/doctor/build
contracts. This chooses Pixi's role; it does not claim every contributor dependency
or platform is already covered by the current Pixi configuration.


## Implemented bounded Linux SDK management — B324, December 17

The relocatable tool bundle now contains a native Goose SDK manager, matched
compiler/runtime/toolchains, a VERSION marker and content-derived development
identifier. scripts/package-sdk-downloads.py creates deterministic per-version
archives, SHA256SUMS/latest metadata and a configurable installer.

The local website endpoint is /downloads/sdk/install.sh. The Bash bootstrap
checks the archive before starting the native manager, which verifies the
manifest and publishes a new SDK directory atomically. The global Bash shim
only dispatches: native Goose owns installation, explicit updates and nearest
project .gandr-version selection. New apps pin the selected SDK. Default updates
retain prior SDKs and do not rewrite project pins. SDKs are paired whole units;
optional extension versions are separate B110 design work, with no new source
resolver. Source checkout builds remain available and do not automatically
install a version manager. Shell startup files are not modified; the installer
provides an env file to source for PATH.

This supersedes the older statements that installation and project selection
are entirely unimplemented. Public release hosting, platforms beyond the
qualified Linux-x64 host, signed release policy and broader manager lifecycle
remain B082/1.0 work. No Git or remote-release action is implied.

## December 17 website bundle input repair

The packager includes current auth/streaming runtime inputs and manifest-selected
SDK/source-sample downloads. A clean isolated bundle and the focused distribution
relocation/download proof both start and serve successfully. See the
[build measurement and packaging evidence](website-build-timing.md). This is
still a platform-specific native preview with libuv/SQLite dependencies.
