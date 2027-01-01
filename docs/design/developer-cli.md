# Gandr developer command

The first B082 CLI slice is the Goose-written `gandr doctor` command:

```sh
scripts/gandr --help
scripts/gandr --version
scripts/gandr doctor
```

The same launcher now has a bounded external-project workflow:

```sh
scripts/gandr new ./hello
scripts/gandr check ./hello
scripts/gandr build ./hello
scripts/gandr dev ./hello
```

`new` writes an executable `build.goose`, a reusable Goose helper at
`src/helpers/math.goose`, and a signal/derived-value starter in `src/App.gsx`
that calls that helper. `build.goose` selects a
safe GSX entry for an application; `check`, `build` and `dev` use
that Goose-owned selection, falling back to a `gandr.json` manifest only for legacy
projects. `build` validates that selection, lowers the real GSX source, emits the page-level browser Wasm, and
builds a native Goose renderer that produces the initial HTML plus the same
versioned state image. The generated page uses the existing generic browser
bridge to resume that image in Wasm. `dev` serves the generated output through
the reserved alternate preview port 5590.

The generated native host, transport, ports module, bridge and Wasm vendor
files live under `build/gandr`; `new` leaves framework internals out of the
authored project. With Playwright installed, run
`node tests/starter-browser.mjs PATH` for the Chromium/Firefox SSR and signal
resumption receipt.

This first project profile is `resumable`. It proves external project
resolution, native request-time rendering, browser artifact generation and
browser resumption; it does not claim dynamic routing, collections, async data,
SSR/SSG selection, auth or deploy adapters. The native HTTP host is generated
under the project build directory and linked with the bounded libuv transport.
It is a development-preview host, not a production server.

The compiler manifest records resolved GSX dependencies and ordinary-Goose
package roots. The consumer launcher uses the manifest's verified `dependencies`
paths for the GSX/Wasm input key, and the original `goosePackages` roots for
package-directory fingerprints and native/Wasm invalidation; it does not parse
generated model/client source to infer imports. A missing, malformed or stale
dependency list conservatively falls back to hashing the complete consumer
`src/` tree until a successful GSX build publishes a fresh manifest. `gandr
check` typechecks the generated native and browser modules, including their
ordinary-Goose imports. A package outside `src/` is therefore still tracked
when its resolved root appears in the compiler manifest, while unrelated
unimported consumer source can reuse the precise GSX/Wasm cache entry.

Two internal single-root previews use the same contributor CLI. Set
`GANDR_PRIVATE_SYNC_OWNER=1` to check, build or watch job-free synchronous
conditional views. Set `GANDR_PRIVATE_COLOCATED_CSS=1` to extract and hot-reload
same-file CSS with the default synchronous view model. Each preview has its
own profile constraints. See [B007](../roadmap/B007.md#january-1-private-consumer-build)
and [B092](../roadmap/B092.md#colocation-prototype-boundary).

Build stages are content-addressed by the Goose executor. The GSX/Wasm,
native-host and asset stages record compact input/output fingerprints under
`build/gandr/cache` and report `built` or `reused` in
`build/gandr/build-report.json`. A source edit invalidates affected stages;
CSS-only edits rebuild assets; missing outputs invalidate their stage. The
launcher does not delete the prior distribution before a successful
replacement, and failed commands do not publish a success marker.
Each stage also records a concise reason: `cache-hit`, `no-cache-marker`,
`missing-output`, `inputs-changed`, or `output-changed`. These report actual
content-addressed input/output checks, not estimates of compiler work.

When the project has an `app.css`, `gandr dev` enables the explicit CSS-only
development capability. The native host reads that absolute source path only
with `GANDR_DEV_MODE=1`, serves a Goose-computed revision and CSS endpoint, and
the browser swaps a stylesheet after the replacement has loaded. Wasm memory,
DOM identity, signals, event handlers and application state remain untouched.
This does not watch or hot-replace GSX, Goose, Wasm, native code or images. A
project without `app.css` uses the ordinary generated asset path.

It reports the pinned Goose v2026.6 and goose-to-wasm v2026.6-10 toolchains,
the current operating-system/architecture probe, and the native C compiler,
`pkg-config`, libuv and Python 3 prerequisites. Node.js and Playwright are
shown separately as optional browser/integration-test tooling. The command is
read-only with respect to project sources and dependencies: it does not install
or download anything. The first launcher invocation may write the generated
`build/gandr` executable, just like the existing formatter/compiler launchers.
In this source checkout, `scripts/gandr` still invokes the Python
`scripts/compiler_bootstrap.py` wrapper to create or refresh that CLI executable
before dispatch. That bootstrap is contributor tooling; once the CLI exists,
the application `build` and `dev` stages run through Goose and do not require
Python or Node in the consumer tool path.

Required failures return a nonzero status and include the expected pinned
version or the supported-host requirement. Optional Node and Playwright package
and browser checks do not fail the command. The current preview accepts only
Linux x86_64 and verifies actual `goose version`/`goosew --version` output
against the pins already named by `scripts/install-toolchain.sh`.

The small native sidecar provides only the bounded process and `lstat`
capabilities needed by the Goose executor because the current Goose standard
library intentionally exposes file/environment primitives rather than a
general subprocess API. Goose owns cache decisions, command parsing, output
and diagnostic wording. A future full CLI can replace those capabilities with
a versioned host API without changing the user-facing report.

The diagnostic and starter remain Linux x64 developer-preview tools.
Versioned local SDK installation and explicit update/rollback are documented
in [installation](../learn/installation.md); they do not establish
cross-platform support, public release hosting or production readiness.

## Filesystem-site profile

The external site builder accepts a Goose-owned `build.goose` selection and
does not introduce a second JSON configuration format. The selection names
the `filesystem-site` profile, a routes directory and one shared GSX file.
The current bounded profile discovers ordinary static GSX routes, pathless
groups and named index files such as `(blog).gsx`, then emits a native route
host and a separate Wasm artifact only for interactive pages.

The helper contract is:

```text
site-build PROJECT_ROOT ROUTES_DIR SHARED_FILE OUT_DIR PUBLIC_DIR
site-build --check PROJECT_ROOT ROUTES_DIR SHARED_FILE OUT_DIR PUBLIC_DIR
```

`PUBLIC_DIR` must be inside `OUT_DIR`; the generated route bundle is built
from its output directory so it can be copied and run from another location.
The compiler manifest records transitive GSX dependencies, including the
shared file, and `--check` typechecks generated native and browser modules.

This profile supports synchronous GSX and Markdown routes with the existing
matched Children/typed-frontmatter layout chain. It rejects dynamic parameters,
RPC/server-function routes and streaming SSR. It supports one
shared stylesheet and conservative rebuilds; route-specific stylesheet
composition remains unsupported. The browser compilation stage now reuses an
unchanged page Wasm only after checking generated model/client/manifest bytes,
live source/package members, compiler/stdlib contents and the saved output hash.
The native host also reuses a matching executable after checking generated
dispatchers/models, imported package roots, staged host/C files, the native
toolchain and output hash. Its report retains `native: "native"` as the output
path and adds `nativeHost: "built"` or `"reused"`, plus the cache reason.
GSX generation/checking remains conservative; this is not a complete incremental
site build. Changed inputs during linking prevent a new cache marker.

`gandr export PROJECT` builds this profile and runs its native renderer offline
into a fresh staging directory. The Goose CLI promotes the completed tree to
`build/gandr/static`, retaining the old export on failure and removing stale
routes by replacing the whole owned tree. Static hosting needs the resulting
HTML/CSS/JS/Wasm files, with no Gandr executable at request time. Standalone
`native --export ABSOLUTE_DESTINATION` accepts only a fresh destination and
rejects symlink segments; it never owns an arbitrary existing output directory.

## Development replacement requirement

B120 now has a bounded state-preserving application replacement slice. It
replaces one synchronous root at a coherent browser load boundary, transfers
compatible typed source values and recomputes derived values in the new Wasm
root. CSS replacement remains independently supported. The opt-in scalar
development coordinator now watches entry/source/known imported files and
rebuilds separately; native worker migration and broader component replacement
remain planned.

The B120 memory contract distinguishes persistent generated component state
from native call-stack locals. Current client state and write queues are
module-level records; suspension uses continuation frames. Planned replacement
occurs at a coherent event boundary and migrates logical source values into
fresh owned storage. It does not preserve an executing CPU stack, and it must
not bypass production schema validation by copying an incompatible image.
Goose data-stack ownership remains compatible with this design without a GC.

The first compiler-side B120 seam is now available only to the development
launcher: `gsxc --dev-state` emits `dev-state.json` and a `dev_seed` Wasm export
for one synchronous root whose writable sources are `i64` or `bool`. The
descriptor uses generated source IDs and names; the export stages typed values
and the normal `flush()` performs the one coherent commit and derived-value
publication. Async frames, effects, keyed/dynamic children, rich values,
removed sources are left at their old value only for the old root and are not
transferred; renamed sources therefore initialize from their new defaults, and
incompatible schemas are rejected. This is a
logical-value transfer seam, not a linear-memory snapshot or production
resumption API. The launcher only enables it for an explicit development build;
general watching, native process migration and broader component replacement
remain pending. The single-root browser candidate swap and its opt-in rebuild
coordinator are implemented and browser-verified.

To try the experimental replacement flow in an external starter, set
`GANDR_DEV_STATE=1` and run `gandr dev`; the launcher enables development mode
and supplies the project CSS path automatically (CSS is optional). A Goose-owned
coordinator watches the entry/source tree and known imported files, runs builds
in a child process, and restarts the host only after a successful build. The
browser polls the dev-only app revision and transfers compatible root `i64` or
`bool` sources into the newly compiled Wasm root. A failed build does not
restart the old host, so its current page remains available; another source edit
triggers the next attempt. CSS edits use the existing independent refresh path.
Native process state, open resources, async frames, effects, keyed or
dynamic children, rich values and schema migration are not transferred.


## Source-backed templates and pending extension selection

`new` copies a complete authored project tree through the Goose-written
`tools/scaffolding.goose`. The checkout and installed bundle use the same files:

```sh
gandr new ./hello
gandr new ./hello --template minimal
gandr new ./site --template=filesystem-site
gandr check ./site
gandr build ./site
gandr dev ./site
# Or export the filesystem site for a plain static host:
gandr export ./site
```

Use `scripts/gandr` in a contributor checkout, or the installed `gandr` command.
The default `minimal` template retains the existing Counter and shared Goose
helper. `filesystem-site` includes named indexes, nested layouts, Markdown,
ordinary CSS and an interactive counter route. Both use executable Goose
`build.goose` configuration. Canonical sources live under `templates/`; their
manifest is internal packaging metadata, not application configuration.
Unknown templates and missing required inputs reject before writing; existing
non-empty destinations are retained. Only explicit authored files are copied.
No project needs Python, Node or the Gandr checkout when using the tool bundle.

Public arguments are parsed by pinned community
[goose-argparse](https://github.com/carabistouflette/goose-argparse), with Gandr
retaining command dispatch and required-position rules. `--` ends options, so
`gandr new -- -example` creates a directory whose name begins with a dash.
Help/version remain standalone flags. The launcher receives NUL-separated
validated arguments without shell evaluation; library results borrow argv only
inside the parsing invocation. The installed bundle includes source/license
provenance in `framework/third_party/dependencies.json`.

Optional UI/i18n/ORM/auth/search selection remains B295 work. There is no
`--with` extension API yet. Offer only combinations supported by each build
profile, without adding unused browser code or changing the Goose configuration
model. A future interactive prompt can use the same deterministic option model.

Verification: `tests/templates.py`, `tests/scaffolding.py`,
`tests/community_dependencies.py`, `tests/community_install.py` and
`tests/community_install_browser.mjs`. The installed checks use an outside-checkout
bundle and projects, a PATH without Python/Node, actual native/Wasm output,
content-verified cache reuse/invalidation and Chromium/Firefox controls.

## Native normal-project watch (B332)

`gandr dev --watch PROJECT` now enables the Goose coordinator for both supported
minimal and filesystem-site profiles. See [native-project-watch.md](native-project-watch.md)
for current polling, exclusion, per-route GSX/Wasm cache, browser reload, failure
retention and state-transfer limits. Earlier CSS-only and scalar-only notes
above describe their narrower slices; normal source watching no longer requires
the scalar state flag. The public option does not enable general rich/async HMR.


## Current scaffold qualification — December22

The minimal scaffold's canonical inputs are `templates/minimal/build.goose`,
`src/App.gsx` and `src/helpers/math.goose`. The standalone
`examples/reactivity/Minimal.gsx` remains a smaller reactivity example; it is
not a byte-identical copy of the current generated project. The
[starter teaching page](/learn/examples/starter) displays all three actual
scaffold inputs.

`tests/starter.py` accepts `GANDR_STARTER_TOOL` to exercise the same workflow
through a selected isolated SDK launcher. It verifies exact template bytes,
new/check/build, no-op reuse, entry and imported-source invalidation, CSS-only
asset rebuild, retained output after rejection, symlink rejection and the
legacy manifest fallback. The normal checkout launcher and relocated candidate
both pass; a restricted consumer PATH excludes Python and Node. Python is
still used by the test orchestrator.

`scripts/check-starter-browser.py` accepts the same launcher selection. Its
fresh-project receipt compares the actual scaffold inputs and verifies native
SSR plus Chromium/Firefox Wasm resumption: count2→3, doubled4→6 and the imported
helper8→12, while retaining the original button node. The local candidate is
not an installed-SDK update or a broader platform/production qualification.
