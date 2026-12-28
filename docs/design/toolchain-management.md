# Toolchain and local project management

This note evaluates whether Gandr should reuse an existing environment and task
manager for installation, scaffolding and local commands. It is a design note,
not a package-manager selection and it does not authorize installing a manager
or adding a lock file to this repository.

## What the current project actually needs

The current build has two different dependency classes:

* The pinned Goose native compiler is downloaded from a GitHub release archive
  and checked by SHA-256. The browser compiler is a separate pinned
  `goose-to-wasm` archive, also checked by SHA-256. The standalone interop
  prototype was retired December27; normal setup no longer clones goose-net.
* Native builds use the host C compiler/linker and development files for libuv.
  The reactor checks `pkg-config --exists libuv` before compiling. The current
  proven machine uses GCC, `pkg-config`, Python 3 and libuv; Make is only a
  convenience wrapper.

Node and npm are test, browser automation and benchmark tooling. They do not
start or wrap the native server. The native developer bundle still needs the
host's compatible libuv, SQLite, libc and libm, as recorded by its distribution
manifest.

That split matters: a package manager can make the host toolchain reproducible,
but it must not silently replace the exact Goose archives or make the runtime
depend on Node.

## Pixi

[Pixi](https://pixi.prefix.dev/latest/) combines locked environments, package
resolution, named tasks, multiple environments and multi-platform package
installation. Its [lock-file model](https://pixi.prefix.dev/latest/workspace/lock_file/)
and [task system](https://pixi.prefix.dev/latest/workspace/advanced_tasks/)
match the desired workflow of a new developer running `build`, `check`, `test`
and `dev` with one project command. Pixi can install packages from conda-forge
and other channels, and can also expose task commands without requiring shell
activation.

There is concrete package coverage for the generic inputs we use: conda-forge
currently lists [GCC](https://prefix.dev/channels/conda-forge/packages/gcc),
[Clang](https://prefix.dev/channels/conda-forge/packages/clang),
[libuv](https://prefix.dev/channels/conda-forge/packages/libuv),
[pkgconf](https://prefix.dev/channels/conda-forge/packages/pkgconf) (the
`pkg-config` implementation) and [Python](https://prefix.dev/channels/conda-forge/packages/python).
The package pages show Linux x86-64 variants and additional platforms, but the
currently proven Gandr build still needs a clean-machine compile test against
those packages before we can claim compatibility. Package names, ABI versions
and compiler activation behavior must be pinned in a future lock file.

Pixi does not currently solve the important Goose-specific question:
the installer uses two custom release archives and a pinned Git repository, not
a known conda package. A Pixi recipe or explicit binary-download package would
need to preserve those versions and checksums. The native C compiler and libuv
ABI also remain platform concerns even inside an environment.

Modular's public documentation is useful precedent: its former Magic workflow
migrated to Pixi, including `pixi init`, channels, tasks and environment
installation. The [migration announcement](https://forum.modular.com/t/migrating-from-magic-to-pixi/1530)
also shows why a project should treat the manifest as the stable interface and
avoid depending on a fork-specific command name.

## mise and uv

[mise tasks](https://mise.jdx.dev/tasks/running-tasks.html) are a lighter
task-runner and tool-version layer. It can describe dependencies between tasks,
run independent tasks in parallel and install selected language tools. It is a
good candidate if Gandr mainly needs a friendly `dev`, `build`, `check` and
`test` graph while the operating system supplies GCC and libuv. It is not a
replacement for a multi-language binary/package environment with a conda-style
libuv dependency graph. Its [GitHub backend](https://mise.jdx.dev/dev-tools/backends/github.html)
and [HTTP backend](https://mise.jdx.dev/dev-tools/backends/http.html) may be
useful for downloading versioned release assets such as the current Goose
archives, but the exact asset pattern, checksum policy and archive extraction
must be prototyped before relying on that path.

[uv tools](https://docs.astral.sh/uv/concepts/tools/) and `uv run` are excellent
for isolated Python scripts and Python CLI tools. They do not manage the native
C/libuv toolchain or the Goose release archives, so uv should remain an optional
Python tooling choice rather than the project-wide environment manager.

## Recommendation

Keep the current checksum-pinned installer and Make commands as the portable
baseline while the developer preview is Linux x64. Evaluate Pixi first for the
next cross-platform toolchain experiment, with mise as the smaller alternative
when only task orchestration is needed. Do not add Pixi as a runtime dependency.

### Goose-owned starter build (first consumer migration slice)

New starters carry an ordinary typed Goose `build.goose` entry declaring the
resumable profile and GSX entry; the older `gandr.json` remains a compatibility
input. An internal compiled-Goose executor runs that entry and performs the
bounded GSX, Wasm, native-host and asset stages. The minimal profile publishes
a native executable, browser Wasm, bridge/vendor assets, CSS and the authored
GSX source. The process bridge is a deliberately small native capability
because upstream Goose's standard library does not yet provide subprocesses; it
is not a general plugin or shell API.

The public `gandr build` and `gandr dev` commands now use the compiled-Goose
executor. Its stage markers live under `build/gandr/cache`; they preserve the
B045 no-op timestamp and CSS-only invalidation contracts, reject generated
symlinks before staging, and publish metadata only after successful commands
and output verification. Python remains contributor-side orchestration for
other repository tasks, not a requirement of an application build. The
source-checkout `scripts/gandr` wrapper still uses Python
`compiler_bootstrap.py` to create or refresh the Goose CLI before dispatch;
that contributor bootstrap is distinct from the Python-free consumer build.

`gandr plan PATH` validates the same build entry and emits a
deterministic line-oriented stage plan with SHA-256 identities. It is an
inspection artifact, not a second configuration format. The focused proof at
`build/consumer-build-review/` includes the preserved native/Wasm app, hashes,
HTTP checks and Chromium/Firefox behavior checks. The consumer path's temporary
tool-only `PATH` contains no Python or Node; repository launcher bootstrap and
unrelated contributor checks may still use Python.

```sh
gandr plan path/to/app
```

The output is intentionally stable and text-oriented so it can be inspected by
an agent or consumed by a later Goose build coordinator. This slice does not
claim a general plugin graph, remote package resolver, cross-platform installer
or a public package-build API.

The eventual division should be:

* Pixi remains contributor-only; it is not selected or required for ordinary
  application users. A later manager may resolve pinned host tools and generic
  dependencies, with a lock file and platform environments.
* A thin Goose-written Gandr CLI owns framework semantics: create a project,
  validate the manifest, invoke GSX/native/Wasm builds, run checks and start the
  development server.
* The CLI reports unsupported host capabilities clearly rather than pretending
  that browser Wasm, server-side Wasm and native libuv are interchangeable.
* `make` remains a transparent fallback for contributors who already have the
  required tools, and the runtime bundle remains independent of any manager.

Before selecting Pixi, verify a clean-machine prototype for each declared OS:
the pinned Goose and Goose-Wasm binaries, C compiler/linker, `pkg-config`,
libuv headers/library, Python orchestration and optional Node browser tests. The
prototype must record package/channel versions, compiler and library ABI, cache
state, checksums and the exact command used. It should also prove that an
application created by the future CLI can build from an unrelated working
directory.

An eventual manifest might look like this conceptually, but is deliberately not
checked in yet:

```toml
[workspace]
name = "gandr-app"
channels = ["conda-forge", "gandr"]
platforms = ["linux-64"]

[dependencies]
python = "<pinned compatible release>"
pkgconf = "<pinned compatible release>"
libuv = "<pinned compatible release>"
gcc = "<pinned compatible release>"

[tasks]
build = "gandr build"
check = "gandr check"
test = "gandr test"
dev = "gandr dev"
```

The `gandr` package/channel and every version in this example are placeholders.
They must not be
implemented by repackaging the current workspace without deciding release
versioning, signatures, source licenses, platform coverage and upgrade policy.
Until those questions are answered, the existing `scripts/install-toolchain.sh`
is the authoritative installation path.

## Open questions

* Should the preview support only downloaded, checksum-verified Goose archives,
  or should Gandr publish platform packages for Goose and Goose-Wasm?
* Is libuv supplied by the environment manager, the OS, or a Gandr-native server
  package? The answer affects ABI support and the native distribution manifest.
* Should the first CLI be a repository-local `scripts/gandr` command or a
  globally installed executable? A local command gives agents deterministic
  versioned behavior; a global command is friendlier after publication.
* Which target platforms are release commitments rather than aspirations?

These questions belong to B082/B093. The current documentation and bundle make
no package-manager or cross-platform installation guarantee.

## Source dependencies and managed versions

Toby favors repository pointers for source packages. The pinned upstream Goose
package documentation already supports `import name from "repository@ref"`,
local directories, cached/offline fetches and one root-declared version per
package. Reuse that foundation before building another resolver. Gandr still
needs GSX/module/build-graph integration (B099/B110); existing native Goose
packages are not automatically browser-Wasm compatible. A proposed Gandr lock
would record resolved commits behind chosen tags, with explicit updates,
local development overrides and conflict diagnostics. No source registry is
required for that model. Pixi remains a separate host-tool/dependency layer.
These are design requirements and preferences, not a newly implemented package
resolver, lock format or updater. See the pinned upstream
`.tools/goose-v2026.5-linux-x64/docs/packages.md` and
[Go Modules Reference](https://go.dev/ref/mod) for comparison.

## Lightweight dependency identity, not a publication system

Toby clarifies that source dependencies need version/snapshot management, not
a full packaging/bundling system. Git is one possible source transport; local
or shared workspaces and Internet-hosted source trees should also be evaluated.
The useful separation is source location versus exact content identity. A
proposed HTTP tree manifest would identify files and hashes under an immutable
snapshot; the build would verify the complete snapshot before adopting it.
Normal builds would follow the lock; explicit updates or a clearly selected
mutable development mode would advance it. Agents could exchange snapshots
without mandatory commits, pushes or release publication. No registry or
source-package archive is selected or required by this direction. Exact
manifest, lock, atomicity, authentication and transitive conflict rules remain
B099/B110 design work. Native runtime deployment artifacts and Pixi host-tool
environments serve separate purposes.

## Completed optional Pixi proof

The isolated Linux x64 environment in [tools/environments/pixi](../../tools/environments/pixi/README.md)
locks Python, GCC, pkg-config and libuv. The real native Goose/libuv probe, Wasm
compile and external starter build in a path containing spaces pass; the second
starter build reuses all four stages. The native executable links to Pixi's
libuv, rather than silently using the system copy. See
[the five-check result](../../results/pixi-toolchain-checks.json).
This confirms Pixi is viable for these host dependencies; it has not been
rejected. Default adoption, clean-machine compiler installation and broader
platform support are still decisions/work, separate from source dependency
management and native runtime distribution.

## Upstream Goose package guidance (December 14 check)

Goose documents source imports pinned to Git refs, local directory imports, root
owned flat dependency declarations, a shared fetched-package cache, goose fetch
and offline operation. Its package design does not use a registry, version ranges
or lockfiles. The project's pinned native compiler exposes fetch in --help.
Sources: https://aardappel.github.io/goose/docs/packages.html and
https://aardappel.github.io/goose/docs/design/packages.html .

Use this as the first foundation to evaluate for Gandr package/import work; GSX,
CSS/build-extension handling and browser/native target separation still need
framework integration. This observation does not implement that integration or
authorize replacing the current dependency tools during the core batch.

Current recommendation from the follow-up discussion: keep Goose as the source
resolver, with Gandr handling GSX/CSS/generated artifacts and target compatibility.
Use immutable commit pins and local paths for the first integration proof. The
proposed Gandr lock and HTTP tree/snapshot transports remain deferred until a
concrete requirement justifies them; no second resolver is being implemented in
the active effects/dependency/string-record batch. The existing shared-import and
build-extension items remain the place for that proof.

Toby accepted this boundary in the follow-up: Goose source dependencies and
fetch/cache behavior are the foundation; Gandr adds framework integration. A
separate resolver, registry, lockfile and HTTP snapshot transport remain deferred.
Start the later integration proof with commit pins/local paths and validate
GSX/CSS/generated artifacts and native/browser capability compatibility.

## Installer, updates and project isolation check — December 17

Current-code review after the run wrap-up confirms a relocatable Linux-x64 SDK
and installed new/check/build/export proofs, not a published shell installer or
an updater. The repository install-toolchain.sh is contributor bootstrap and
installs fixed Goose/compiler dependencies under .tools; it is not the consumer
Gandr installer. packages/cli/gandr.goose exposes no update/use/install command.
The SDK launcher derives its framework and pinned native/Wasm tools relative to
its own bundle. Separate bundle paths can therefore be selected manually, but
no two-release compatibility qualification, automatic project-version selection,
version manager or rollback workflow is implemented. Build cache fingerprints
are not version pins.

The existing B082 direction remains appropriate: project-selected Gandr/paired
native-Wasm toolchains, side-by-side immutable versions, explicit upgrades and
retained older versions; keep Goose's source-package fetching/pins as the
separate dependency mechanism. Do not require Pixi or a general-purpose package
solver for ordinary consumer commands. No command/config syntax is selected by
this discussion and no implementation was started.

Both Awesome Goose and Goose Index were consulted again. Goose Index now lists
[bgourlie/gander](https://github.com/bgourlie/gander), an Apache-2.0 project whose
README advertises a Go-built Goose version manager, install/self-update commands,
side-by-side releases and per-folder .goose-version selection. Its scope is the
upstream Goose compiler, not the full Gandr compiler/runtime/browser-Wasm SDK.
Recommendation: evaluate adaptation/reuse for the native compiler portion before
building an equivalent manager. This is discovery, not adoption: individual
source-file retrieval failed in this review, no candidate executable was run,
and pinned Goose-to-Wasm, full SDK pairing, platform prerequisites and update
integrity still require qualification. Preserve Gandr's consumer constraints.


## B324 implementation and reuse review — December 17

The pre-push requirement is now B324. It implements a native Goose SDK manager
using the existing pinned stdlib/os/json/SHA-256 and process boundary. A small
Bash bootstrap verifies the download and starts that native manager; the global
shim delegates version policy to Goose. Consumer builds do not add Python, Node,
Go or a package solver. Core compiler/runtime/browser/native-Wasm files remain
inside one immutable SDK. `.gandr-version` is a small bootstrap selection file,
not another application build-configuration language. `build.goose` stays the
authoritative executable application build configuration.

Both Goose directories were revisited. Actual bgourlie/gander source was then
retrieved using direct read-only HTTP (main.go, internal/proxy/proxy.go, go.mod
and LICENSE), superseding the earlier failed web-file fetch. It is Apache-2.0
and uses Go1.27; its proxy dispatches specifically to upstream Goose and supports
project pins/explicit versions. It does not provision Gandr's paired browser
compiler and complete SDK. Recommendation: follow the established side-by-side
selection model, reuse Gandr's current SDK/Goose OS machinery, and avoid adopting
a second compiler manager merely for the native compiler portion. No Gander
source is copied, installed or executed. A broader future integration needs its
own qualification.

Focused HTTP tests cover a real curl-to-Bash install, archive and manifest
verification, two project pins, explicit default updates, explicit project
upgrade/rollback, missing-pin rejection and changed-archive rejection. Fixture
versions intentionally share current compiler binaries; this is not evidence of
backward compatibility between historical Gandr releases. Interrupted-install
receipt recovery, manager protocol upgrades and the wider host matrix remain
release hardening work, rather than expanding the first proof into a package
manager. Optional extension-version compatibility remains B110 design only.

B324 final publication: build/installer-dec17/publication.json records the actual
native website one-line pipeline, stage/main HTTP archive hashes, two-browser
Contributing/installation Source checks, two-project SDK fixtures and installed
external app builds. The public release host is unconfigured; local installer
URL is http://localhost:5575/downloads/sdk/install.sh. The SDK pins Gandr and its
paired Goose/Wasm/framework files; host C/compiler/libuv prerequisites are not
a fully isolated native environment. Optional independent extension pins remain
B110 design, with compatible SDK APIs and target capabilities required.

B312/B082 follow-up: the existing editor formatter uses its configured executable
or a checkout-local formatter; managed SDK-aware formatter discovery and one LSP
per root in a multi-root/multi-SDK editor workspace need a focused integration
pass. The current single-workspace LSP uses its workspace working directory for
SDK selection. Do not describe CLI project selection as a complete multi-root
editor environment implementation.

## Proposed public download hosting — December 19

Use GitHub Releases for matched SDK archives, SHA256SUMS and the generated small
bootstrap installer, with exact version tags and a documented latest channel.
The installer source remains an ordinary repository file; compiled archives
belong in release assets rather than Git history. GitHub Packages is not needed
for a tarball-based native SDK. A stable website installation URL may redirect
to the released installer after the public host/domain is established.

Current `scripts/install.sh` and `packages/cli/sdk_manager.goose` resolve a
mirror-style `latest` file and `<version>/SHA256SUMS`/archive layout. GitHub
release tag/asset URLs differ: adapt both shell bootstrap and native updater,
including latest versus explicit versions, before replacing local documentation
links. Preserve checksum/manifest validation, immutable installed SDK versions,
project `.gandr-version` pins, local test sources and explicit upgrade/rollback.
No public release, URL change or publication was performed in this discussion.
This is B082/B085 follow-up to the completed local B324 installer proof.

## Optional application Pixi environment — December 20

Tracked as B346: an optional environment for developers building their own
applications, distinct from the framework's contributor environment.

The optional template ignores an inherited global `GANDR_HOME` and derives a
project-local `GANDR_PIXI_HOME` (default `.pixi/gandr`) before invoking the
managed installer. Its launcher locates the installation relative to that
directory; `.gandr-version` still selects the matched SDK. Pixi can activate
that installation using an activation script sourcing its generated `env` file,
and manage the C compiler, pkg-config and libuv separately. Keep local SDK
files ignored. The installer defaults to the published GitHub release asset,
falls back to authenticated `gh release download` for a private beta, and
accepts explicit URL/mirror overrides for tests.

There is no first-party Conda recipe/channel for `pixi add gandr`, and a custom
installer task would not put SDK archive identity into `pixi.lock`. Prefer
reusing the installer and project pin for optional integration now; evaluate a
Conda package only if direct Pixi resolution is required. Do not require Pixi
for application users. Rechecked Awesome Goose and Goose Index; no additional
Goose library is needed for this environment-composition question. Pixi's
[activation documentation](https://pixi.prefix.dev/latest/workspace/environment/)
describes the script/environment mechanism.

The first consumer slice is now available as [the optional application
template](../../templates/pixi-gandr/README.md). It supplies `pixi.toml` tasks
for `install`, `check`, `build`, `export` and `dev`, with a small shell bridge
that derives a project-local `.pixi/gandr` home and invokes the installed
Gandr launcher. It accepts an exact version and optional local distribution
mirror through the existing checksum and manifest verifier. This keeps Pixi's
dependency lock and Gandr's SDK identity separate rather than creating a
second resolver. The focused proof under `tests/pixi_consumer.py` installs two
isolated projects from metadata-distinct `0.1.0-beta.1` and `0.1.0-beta.2`
fixtures, checks/builds/exports both, verifies stale-pin rejection and confirms
an ambient global SDK home is untouched. The second fixture intentionally
shares the compiled binaries because only one published release is available;
cross-release compatibility remains pending. It is not a Conda package or
cross-platform claim.
