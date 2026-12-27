# Optional packages and build integrations

Current accepted direction: executable Goose build configuration, no new JSON
format until needed; standalone Gandr installer at launch; importable source
packages plus tool entries and matching prebuilts; no Python/Node/Pixi requirement
for ordinary app development. Pixi is contributor tooling. B201 upstream Goose
tool-distribution PR is post-go-live. These decisions supersede earlier JSON-first
and upstream-first proposals below; implementation remains separately tracked.

The first accepted development integration is deliberately narrower than a
general watch/HMR graph: `gandr dev` may replace an application's `app.css`
through a native Goose revision/CSS endpoint and a small browser stylesheet
capability. It does not reload GSX, Wasm, native code, images or application
state, and the endpoints are enabled only by the explicit development mode.

Discussion proposal, December 10, 2026 (B110/B109). The repository layout makes
room for this model; it does not implement a plugin engine or new config API.

## Package boundaries

Core compiler/tooling and runtime have named roots under `packages/`. Substantial
optional first-party libraries live under `extensions/`. Search and
accessible UI primitives are candidates. Keeping them in one repository does
not require every application to compile or ship every library, or require
independent package publication immediately.

A package would own its ordinary Goose/GSX source, tests, examples and docs.
Runtime library imports and build integration are separate concerns. A UI
component library can use normal imports without a hook. A search library can
supply both an index-building tool and runtime query/UI code.

The UI subproject is now scaffolded at `extensions/ui/`, separately from website
authoring and compiler code. The website has an Extensions area for optional packages and a separate Tools
area for developer utilities, with explicit available/planned labels.
Source, styles, tests, examples and docs belong to the owning package; website
source displays and previews should use those real inputs. This layout decision
does not implement the component suite or a package installation mechanism.

General application imports, dependency resolution and native/browser package
capability boundaries are still B099 work. No new import spelling is selected.

## Initial search behavior

Initially the application build generates static search artifacts from known
documentation content. The browser executes queries against those files; no
live search server, crawler or runtime index maintenance is needed. Static
index production and runtime query execution are distinct.

A future runtime index builder could reuse the same tokenization/index model
without going through the application build. That is an architectural direction,
not an initial feature requirement. Pagefind and Starlight provide references,
not a commitment to reimplement their entire feature sets.

The indexer should consume canonical content, routes and heading identities.
It should not maintain a second handwritten page list or include repeated
navigation/footer/source-display chrome. The exact heading IDs must match the
published pages, including generated collision suffixes. Dynamic request-only
content is not automatically available at build time. Static indexing does not
require claiming that all SSR pages are already SSG-exportable.

## Application configuration

Prefer one application configuration with typed validation, enabling selected
build integrations and their options. Reuse a format the Goose toolchain can
parse rather than introduce another language solely for configuration.
`gandr.json` is a candidate, not an implemented/accepted filename or schema.

Configuration needs to express which integrations run, their content selection,
options and declared outputs. Ordinary library imports decide what runtime
code an app needs; enabling an index-generation step should not silently inject
an unrelated UI/runtime into every page.

The project-local config/ports.json remains an actual development/test port
configuration. Its relocation does not turn it into general application config.

## Build extension contract

Keep one framework-owned build plan. Integrations contribute declared work and
artifacts to that plan rather than mutating arbitrary internal state through
many unrelated lifecycle callbacks.

Two distinct needs should guide phase design:

1. Source generation before checking/compilation, if an integration produces
   Goose/GSX or typed registries.
2. Content/asset generation after the required route/content information is
   available, but before final asset fingerprints and deployment publication.
   Static documentation indexing is the first concrete use case.

Exact phase names and exposed manifests remain open. Dependencies should form
an ordered plan: discovery/content -> required generation -> compilation and
static content -> search/assets -> fingerprints/publication, with ordering
based on actual inputs rather than a global barrier wherever unnecessary.

Each task declares source/config/tool versions, inputs, output paths and
relevant target/host settings. Those become incremental cache keys. Changes to
one document should invalidate the relevant search artifacts, not unrelated
native/browser code. Removed pages must disappear from the index. Outputs
publish coherently so stale manifests cannot point at half-written files.

Goose should own plan semantics and validation. Existing Python orchestration
may execute processes and copy/publish outputs, following the current compiler,
documentation-test and site-build boundary. Build extensions could be compiled
Goose tools communicating through versioned manifests; they do not inherently
require dynamically loaded libraries, escaping callbacks or a JavaScript
plugin runtime. That execution contract still needs discussion and tests.

## Decisions to discuss before implementation

- Config format/schema and package discovery versus explicit selection.
- Minimal manifest/artifact types and phase/dependency contracts.
- Compatibility/versioning, diagnostics and source locations for package tools.
- Search tokenization/Unicode, ranking, snippets and heading weighting.
- Index splitting/loading, stable URLs and reproducible/incremental output.
- Shared native/Wasm query logic, browser input/keyboard capabilities and GSX UI.
- Whether to start with an adapter or a deliberately bounded Goose search kit.

When an agreed slice lands, include configuration/package authoring guides,
Learn/Reference material, actual checked examples and regeneration/cache tests.
No unsupported-feature guide should be published merely to fill the docs tree.


## UI dependency discussion — December 14

Toby rejects adding React as the UI foundation. Keep reusable components in
extensions/ui/ authored in GSX/Goose with ordinary CSS. The existing browser host
bridge is not a generic JavaScript package integration/build mechanism.
Framework-independent JavaScript helpers can be evaluated individually; none
are selected by this discussion. A future integration would need pinned source
and licenses, declared build inputs/outputs, matched typed adapter signatures,
owned mount/disposal, callback scheduling and explicit DOM/state authority.
Prefer GSX ownership of rendered nodes; an external widget that owns its own
subtree would require an explicit boundary and is not implemented. Loading an
ES module is separate from adapting its state, lifecycle and callbacks. Browser
JavaScript reuse does not require a Node server; the dependency's build-tool
requirements would need separate evaluation.

Upstream references checked: shadcn's
[July 2026 change](https://ui.shadcn.com/docs/changelog/2026-07-base-ui-default)
makes Base UI the default and retains Radix support. Both relevant primitive
libraries are React-based
([Base UI](https://base-ui.com/react/overview/about),
[Radix](https://www.radix-ui.com/primitives/docs/overview/introduction)).
[Zag](https://zagjs.com/guides/framework-adapters) offers framework-independent
behavior machines with an explicit adapter requirement;
[Floating UI DOM](https://floating-ui.com/docs/getting-started) provides positioning
without a React renderer, not a complete accessible component suite. These are
research references, not adopted dependencies or implementation authorization.


## Accepted documentation boundary — December 14

Optional packages and integrations have their own Extensions listing and package
documentation sections. Core language/runtime reference and developer tooling
stay separate. First-party extensions are conveniences, not mandatory platform
features; users may choose alternatives or author their own. Keep each package's
implementation status explicit and publish its real source/examples. This is a
documentation/architecture boundary; it does not implement plugin loading,
installation or a replacement API contract.

## Vite-style flexibility discussion

User asks how Gandr can offer Vite-like build configuration/extensibility while
using the Goose toolchain. This is a recommendation, not approval to implement
the plugin engine or replace the active route-layout work. Current starter
gandr.json is a real bounded format; the broader schema below is not implemented.

Propose one validated application config for ordinary choices and named build
environments. Keep build mode (development/release), compiler target (native or
Wasm), host profile (native server, specified Wasm host, Cloudflare adapter) and
capabilities distinct. Integrations contribute typed tasks to a Goose-owned graph:
source/type generation; source loading/transforms; canonical content/route consumers;
assets; packaging; and eventually watch/rebuild/hot-update participation. Tasks
declare inputs, outputs, dependencies, tool/config identities and target settings
for caching, concurrency, diagnostics and invalidation.

Advanced logic belongs in ordinary Goose extensions, not another scripting DSL.
A compiled executable with a versioned manifest protocol is a feasible first
boundary; no dynamic library or Node plugin runtime is inherently required.
It may invoke external tools explicitly. Runtime imports and build integration
remain separate; enabling an integration must not silently add a UI to each page.

Use translation generation and static search to validate the smallest useful
contract before committing to a broad plugin API. Existing Python orchestration
and the conservative starter stage cache are foundations, not completed B110.
No Vite plugin compatibility or broad environment support is claimed.

Primary references checked: [Vite Plugin API](https://vite.dev/guide/api-plugin),
[environment plugins](https://vite.dev/guide/api-environment-plugins) and
[framework environments](https://vite.dev/guide/api-environment-frameworks).
Vite separates shared/global hooks from per-environment module processing; its
Environment API is currently documented as release candidate. Recheck details
before adopting any specific upstream API.

## Accepted update: executable Goose build configuration

Toby selects ordinary Goose itself for the new build configuration/program.
Defer choosing a new JSON or other declarative format until a concrete need
arises. This supersedes the preceding JSON-first recommendation. Existing
bounded prototype app.json/gandr.json inputs are not silently migrated by this
discussion; B110 must define their transition when the new build contract lands.
No second scripting DSL or Node requirement is selected.

Reuse upstream Goose native packages and .build sidecars: direct C sources,
include directories/defines/platform flags/system libraries, and optional
CMake-backed packages where the C dependency already uses CMake. The executable
Goose build program can select/configure tasks and invoke these mechanisms. A
.build file is upstream declarative metadata that looks like Goose; it is not
itself a general executable Goose build script. Package-specific CMake does not
make Gandr's compiler or main build require CMake. Existing SQLite/transport
adapters already use direct C-source linkage.

A typed Goose wrapper/extern interface owns the FFI contract. Target-specific
artifacts must distinguish native libraries, browser-compatible Wasm builds and
host adapters; a native C binary cannot simply be linked into browser Wasm.
Preserve server-only dependencies behind generated server calls as appropriate.
[Upstream C/package build support](https://aardappel.github.io/goose/docs/packages.html)
was checked against the pinned local docs. The plugin/build-graph implementation
is still a separate B110 pickup; active B200 route layouts continue.

## Goose package distribution discussion

Toby asks whether Gandr can be distributed through Goose dependencies. It can
expose runtime modules and build APIs as importable Goose source packages, with
C integration/supporting assets where needed. Suggested boundary: application
roots import runtime packages; executable build.goose roots import a separate
Gandr build library. Goose owns fetching and source/ref identity for both. This
is a packaging proposal, not an existing importable Gandr API.

The current monorepo needs deliberate package entries/exclusions/source layouts
(or release source views) before such consumption works; do not assume a repo
URL alone makes every subproject independently importable. Keep the installed
CLI and pinned native/Wasm toolchain provisioning separate: the documented Goose
fetch/build commands do not establish a global executable-tool installer. A
bootstrap/prebuilt distribution can complement Goose-managed source dependencies.
No new package resolver or toolchain-download-on-import behavior is selected.

## Package assets and Gandr source files

Goose packages can carry GSX/CSS/assets as data alongside their valid Goose
entry. A local-package proof at build/package-assets-proof imports widgets,
embeds Button.gsx/theme.css from the package and asserts their actual contents.
Native compile/execution passes without asking Goose to parse the GSX as Goose.
This validates the asset-carrier boundary, not complete remote/GSX resolution.

Goose remains the proposed source fetching/versioning foundation; B099/B110 must
supply Gandr component discovery, source provenance, target rules, CSS/assets
and cache integration. A thin Goose package entry can expose build inputs;
embed_file is one tested mechanism, not a final mandatory package manifest ABI.
Direct .gsx imports are not made to work merely by fetching a repository. No
new JSON package schema or separate source resolver is selected.

Current distribution decision: own Gandr installer at launch. Upstream Goose
package-tool support will be proposed through a PR after go-live (B201), and is
not a blocker for the build library, package boundaries or launch. This supersedes
recommendations to depend on new Goose exec/install commands initially.

## Render-wait settings requirement

The agreed Goose application configuration should expose the selected SSR
initial-wait policy. User requests global defaults with per-page and possibly
per-component controls. Current recommendation (not approved API): a page budget
replaces the app default, with optional use-site boundary caps under that page's
absolute deadline. Provisional default0ms; positive waits configurable. Do not
confuse this with compiler execution timeouts, task I/O deadlines or Reveal
ordering. No new JSON settings file or GSX attribute spelling is selected.
B020 implements streaming policy; B110 owns configuration/build integration.


## Accepted package and product direction — December17

Gandr is a batteries-included framework with replaceable first-party packages.
Core and optional packages may sit beside each other in the monorepo and receive
the same documentation, examples and maintenance standard. Dependency boundaries
remain explicit: compiler/runtime are fundamental; UI, ORM/database, auth, i18n,
prompts and search are selectable first-party capabilities.

Scaffolding should offer a recommended stack while allowing opt-out and supported
substitutions. Opt-out must remove unused source/build/native dependencies and
browser payload rather than merely hide a feature. Integrations need documented
interfaces; package placement does not imply every internal compiler/runtime ABI
is a stable public extension interface or independently versioned product.

This is the B093/B110 direction. Existing supported scaffold choices and bounded
packages remain the implemented contract; broad automatic integration/default
selection stays B295 and related owners. Review community Goose libraries first
and reuse qualified packages behind the same concise authoring API where useful.
No new library replacement, package resolver or migration is authorized by this
design discussion.


## Managed local workspace packages — December17

First-party extensions should exercise the normal managed package inclusion
pathway even while their source resolves to a local workspace directory. A
package is managed without being published or addressed by a Git repository.
Keep source location, logical package identity and exact dependency/content
identity separate. Local edits participate in declared build inputs, target
capability checks and incremental invalidation, without requiring commits.

The website should consume extensions through that same supported package
contract, not privileged repository-only includes. Downloaded sources may later
resolve through the same interface. Reuse Goose package/import conventions and
existing Gandr build machinery; this does not select a new manifest syntax,
registry or dynamic plugin loader. B110 owns resolution/integration; B320 should
exercise the supported local path while preserving the honest limits of today's
partial package support. B321 documents local versus downloaded use and optional
battery configuration.

## Accepted build-mode direction — December18

User approved separating application development/release mode from native versus
browser targets and from the optimization used to build our own tools. Proposed
command mapping: gandr dev selects fast checked development builds; gandr build
selects release builds. Express configuration in Goose. Native release starts
with checked C-O2; browser Wasm starts with O2 pending size/speed evidence. Do
not remove Goose runtime checks merely to select release mode. Current app
builder flags are still the implemented checked native/O2-Wasm slice; the full
mode-selection API is not implemented by agreeing to this direction. B334 in
0.4 tracks measured native release O2-versus-O3 selection, not implementation of
that future measurement now. First-party tool builds use checked optimized C;
upstream Goose is the pinned prebuilt release, not rebuilt by Gandr tooling.


## December26 installation policy — accepted constraint

Project-local tool binaries are desired under B110. Reuse Goose's pinned source
fetch/build primitives while keeping installation separate: fetch, verify and
unpack only; no package-provided install hooks, automatic build/generation or
executable probes. Explicit build/run operations remain code-execution boundaries,
including package CMake. This requirement supersedes any earlier suggestion that
adding a package might immediately run its preparation. A build integration's
metadata must be readable without evaluating its code. Exact declarations and
project-bin command resolution remain design work. Existing source-scaffold copy
already avoids executing its build entry; the SDK bootstrap installer itself is
a separate trust boundary and should be documented as such.


### Restricted build-stage proposal (not yet implemented)

Toby asked whether builds should be restricted too. Proposed defaults:

- Dependencies are fetched separately; ordinary build tasks have no network.
- Tasks read declared project/dependency inputs and write declared generated
  directories, with read-only source/dependency trees.
- Pass named environment values, rather than inherited credentials/secrets.
- Execute explicitly declared tools, not package lifecycle hooks or implicit
  arbitrary shell strings; apply process/time limits and owned cancellation.
- Inspecting metadata or requesting a plan must not evaluate package code.
- Separate run/deploy permissions from build permissions; deployment credentials
  are not automatically exposed to compilation.

These need real host/OS enforcement. `--offline` suppresses Goose dependency
fetching, but is not an OS network/filesystem sandbox for CMake or other tools.
Current Gandr build.goose is executable trusted code and is evaluated by plan,
check and build; the current implementation does not satisfy this proposed
restricted-plan boundary. B110/B082 must choose an inspectable declaration model
and explicit execution contract before it can be described as restricted.
This discussion does not authorize a second config format or broad sandbox
implementation while the terminal-output task is being completed.
