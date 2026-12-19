---
title: "Development workflow / Gandr"
description: "Create and build an external Gandr starter with the Goose developer command."
eyebrow: "BUILDING APPS"
---

# A project outside the checkout.

Create a small project, check its source, and run native rendering with browser Wasm resumption.

## Create and check a project

Use `gandr` from the developer-preview bundle described in [quick start](../quick-start.md). Contributors may instead use `scripts/gandr` from the checkout. The commands below use the checkout launcher:

```sh
scripts/gandr new /tmp/hello-gandr
scripts/gandr check /tmp/hello-gandr
scripts/gandr build /tmp/hello-gandr
scripts/gandr dev /tmp/hello-gandr
```

Open the alternate development port, `http://localhost:5590/`. Stop this process before starting another app on that port. `doctor` checks local toolchain prerequisites; `check` also checks the actual GSX and generated Goose source.

The starter copies the [actual minimal component](../../../examples/reactivity/Minimal.gsx). The generated executable `build.goose` selects the supported resumable profile and entry file. Authored app code stays in `src/App.gsx`; the native host, browser bridge and tool artifacts are generated under `build/gandr`. No Git repository is initialized.

## Native rendering and browser state

The native Goose host renders the initial page and state image. Browser Wasm resumes that image and handles signal updates through the generic browser bridge. The Goose-written executor owns the consumer build and stage cache. Python bootstraps tools in a contributor checkout; Node is optional browser-test tooling. Neither supplies the application server runtime.

This starter is a bounded synchronous profile. It does not establish general application imports, dynamic routing, async UI boundaries, database support or production deployment.

For editor feedback, [`gandr lsp`](../../reference/editor.md) exposes the compiler-owned GSX language
server over stdio. It provides diagnostics plus bounded component-name
completion (after `<`), a component Outline view and component-prop hover information from the compiler's
real parser/import/lowering path. Hover is returned only for an exact component
identifier in a declaration or tag; comments, strings and unrelated tokens
return no result. Completion truncation is reported as incomplete. This mode
does not provide rename, references or async project analysis.

## Rebuild what changed

The build reports four stages: GSX, Wasm, native host and assets. Content and output hashes let unchanged stages reuse their artifacts. Editing the component rebuilds dependent targets; editing `app.css` rebuilds the asset stage. Generated framework files stay out of authored source.

`build/gandr/build-report.json` records each stage as `built` or `reused`, with a reason: `cache-hit`, `no-cache-marker`, `missing-output`, `inputs-changed` or `output-changed`. These reasons describe the checked stage inputs and artifacts; they do not identify a single changed source line.

After a successful build, validated compiler dependencies identify the imported
GSX and Goose files. Editing an imported file invalidates its dependent stages;
an unrelated unimported source can reuse them. Missing or stale dependency
metadata falls back to the complete source tree until a fresh build succeeds.
Package directory membership and toolchain inputs remain conservatively tracked. See [shared GSX modules](modules.md)
for source reuse and the website's transitive page-dependency cache. This is not
incremental compilation of individual C functions. An invalid check fails before
replacing the running app's output.

## Watch a normal application

Run [`gandr dev`](../../reference/compiler.md#build-and-check) with `--watch`:

```sh
gandr dev --watch /tmp/hello-gandr
```

This works with the minimal starter and the filesystem-site starter. The native
Goose coordinator polls authored files and known compiler dependencies, batches
nearby edits, and runs one build at a time. Generated `build/` files do not
trigger another build. With no changes, it does not invoke the compilers.

A routed app reuses unchanged page GSX and Wasm artifacts. Changing a shared
component or imported helper rebuilds the pages that depend on it. In filesystem-site watch builds, the native
server loads changed route modules while it keeps running. Host or SDK changes
can still require a server rebuild. Production builds link the combined route
bundle. The cache
checks source content and generated output bytes, rather than relying on file
modification times.

The current backend keeps serving while a replacement builds. Compilation
failure leaves the last successful backend and browser page running. After a
successful build, the browser reloads with matching HTML, state and Wasm. A
filesystem-site route edit retains the native server; the minimal single-root
profile replaces its backend. Ordinary reloads reset application values;
compatible scalar state transfer is a separate opt-in described below. Editing
an existing root `app.css` replaces its stylesheet without reloading the page.
New and removed routes are rediscovered on each rebuild.

Routed projects keep one native GSX compiler service alive across watch builds.
It reuses the parsed shared GSX include when its dependencies are unchanged,
while each changed page gets private compilation state. Unchanged pages still
reuse their checked outputs. A failed page compile cannot alter the retained
shared parse. See the [compiler build model](../../reference/compiler.md#page-compilation).

The installed command needs the bundled Goose tools and native build
prerequisites, without Python or Node. The watcher is development tooling on
port 5590, not a production deployment process. Only one app can use that port
at a time. Stop it with Ctrl-C; its owned builder and server processes stop too.
Hidden directories, symlinks, `build`, `dist` and `node_modules` are excluded
from project scans. On the supported Linux host, filesystem notifications wake
the watcher and a25ms quiet window groups saves. One build runs at a time; edits
during compilation are handled afterward. Periodic recovery scans and polling
fallback retain change detection. This is whole-stage reuse, not compiler
function-level incremental code generation or general hot module replacement.
Without `--watch`, the command builds and serves once.

## Change CSS without resetting state

For the minimal starter, or either supported starter with `--watch`, when `app.css` exists as [`gandr dev`](../../reference/compiler.md#build-and-check) starts, editing that file replaces the active stylesheet after the replacement loads. The current DOM, signal values and Wasm module keep running. You can change the counter, edit CSS and see the new styles without losing the count.

CSS replacement is independent from application replacement. Ordinary
build/native serving does not enable development endpoints.

## Replace a scalar root during development

The experimental state-preserving path is opt-in for a developer preview. Set
the internal state flag when launching the dev host:

```sh
GANDR_DEV_STATE=1 scripts/gandr dev /tmp/hello-gandr
```

The Goose coordinator watches the entry, project source tree and known imported
files. Editing a component or helper rebuilds in a separate process while the
current backend remains available. A successful build restarts the native host
on the same development port. The browser sees the new
application revision, creates and validates a fresh Wasm root, then transfers
compatible root `i64`/`bool` source values by stable name and type. New source
names initialize from their defaults; removed or renamed old sources are not
transferred. Derived
signals are recomputed by the new build, so changing a formula does not lose
the current source value. A failed build is not published and the old running
host/page remains available.

This first slice supports one synchronous root only. Async work, effects,
keyed/dynamic children, rich values, schema migration and native open resources
are not transferred. Ordinary dev sessions keep their existing behavior; this
automatic rebuild path requires the opt-in flag above.

The [development rebuild example](../../../examples/development-reload/src/App.gsx) shows the
actual component and imported helper used to check successful edits, failed
builds and repairs. CSS refresh stays independent and does not restart the backend.

## Safe tool bootstrap builds

The nine framework tool launchers share a content-checked native bootstrap.
Unchanged source, toolchain, command and output bytes reuse the existing tool;
backdated file edits still invalidate it. A per-output lock prevents competing
builds. Failed compilation, observed input changes or cancellation preserve the
previous executable, and interruption retires the compiler's owned processes.

This protects tool bootstrap publication. It does not provide a general import
graph, file watching, hot replacement or a transaction over every application
build output. Executable and cache metadata are separate atomic replacements.
See [incremental builds](../../design/release-plan.md) for the remaining incremental-build work.

## Editor support

The private Gandr (GSX) VS Code extension provides TextMate highlighting for
Goose, GSX and Goose/GSX Markdown fences, plus the Goose-written GSX formatter.
Download the versioned [VSIX](../../../editors/vscode/README.md), then install
the downloaded file with `code --install-extension gandr-gsx.vsix`. The
[download manifest](../../../editors/vscode/README.md) records the exact version,
size and SHA-256 checksums; the individual [GSX grammar](../../../editors/vscode/syntaxes/gsx.tmLanguage.json),
[Goose grammar](../../../editors/vscode/syntaxes/goose.tmLanguage.json),
[Markdown grammar](../../../editors/vscode/syntaxes/markdown.tmLanguage.json) and
[language configuration](../../../editors/vscode/language-configuration.json)
are also available for editor integrations.

The VSIX does not bundle `gsxfmt`. In a trusted workspace, the extension finds
`scripts/gsxfmt`; an external starter can set `gsx.formatter.path` to its
trusted formatter executable. Set `gsx.format.printWidth` (default 80) for narrow source layouts; the CLI exposes the same target as `--print-width`. Literal and rendered text are preserved even when they exceed the target. This is a private extension, not a Marketplace
or Open VSX publication, and includes a thin client for [compiler-owned synchronous GSX diagnostics](../../reference/editor.md).

## Development replacement is separate

The scalar root replacement above remains narrower than general component/Wasm
hot replacement. The opt-in coordinator automates successful rebuilds and
restarts; it does not migrate async/effect/keyed or backend process state.

The optional Pixi environment experiment verifies host compiler and library dependencies with the existing Goose binaries. It is separate from source dependency/version management and is not a required runtime dependency.

## Build a filesystem site

The first external site profile keeps build selection in Goose. A project can
describe its routes and shared GSX file from `build.goose`, then use the same [`gandr check`](../../reference/compiler.md#build-and-check), [`gandr build`](../../reference/compiler.md#build-and-check) and [`gandr dev`](../../reference/compiler.md#build-and-check) commands.

Read the complete [filesystem website project](../../../examples/apps/filesystem-site/README.md), including
its actual executable configuration, route files, shared component and CSS:

<!-- gandr:example {"ref":"ExampleFilesystemSitePlayer"} -->

**`build.goose`**

```goose
// Selection consumed by the external filesystem-site builder.
import std;
import os;
fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
```


**`routes/index.gsx`**

```gsx
fn Page() {
    return
    <main>
        <h1>Home</h1>
        <SharedNote />
    </main>
    ;
}
```


**`routes/about.gsx`**

```gsx
fn Page() {
    return
    <main>
        <h1>About</h1>
    </main>
    ;
}
```


**`routes/blog/(blog).gsx`**

```gsx
fn Page() {
    return
    <main>
        <h1>Blog</h1>
    </main>
    ;
}
```


**`routes/counter.gsx`**

```gsx
fn Page() {
    signal count = 0;
    return (
        <main>
            <p data-count={count}>{count}</p>
            <button onClick={() => count++}>Increment</button>
        </main>
    );
}
```


**`components.gsx`**

```gsx
fn SharedNote() {
    return
    <p class="shared-note">Shared GSX component.</p>
    ;
}
```


**`app.css`**

```css
:root {
    color-scheme: light;
    font-family: system-ui, sans-serif;
    color: #202020;
    background: #fafafa;
}
body {
    max-width: 56rem;
    margin: 2rem auto;
    padding: 0 1rem;
    font-size: 1.125rem;
    line-height: 1.6;
}
button {
    padding: 0.5rem 1rem;
    font: inherit;
    cursor: pointer;
}
.learn-shell > nav {
    display: flex;
    gap: 1rem;
    border-bottom: 1px solid #d4d4d4;
    padding-bottom: 1rem;
}
.learn-shell article {
    max-width: 44rem;
}
.eyebrow {
    font-size: 0.8em;
    font-weight: 700;
    text-transform: uppercase;
}
```


**`README.md`**

````markdown
# Filesystem-site sample

A complete seven-route Gandr project with shared GSX, nested layouts, typed
Markdown, one stylesheet and interactive counters. Build configuration is ordinary Goose in `build.goose`.

With Gandr installed:

```sh
gandr check .
gandr build .
gandr export .
gandr dev .
```

From the framework checkout, pass `examples/apps/filesystem-site` as the project
path to `scripts/gandr`. The build output is `build/gandr` inside this project.
Run its native executable with that directory as the working directory. Copy
the whole output tree to relocate it; copying only the executable omits assets.

`gandr export .` writes a clean static site under `build/gandr/static`. Serve
that directory with a normal static host: it contains HTML, CSS and the counter's
Wasm/browser assets. It needs no Gandr server at request time. A failed export
retains the last successful static tree; deleting a route removes its old HTML
from the next successful export.

Routes: `/`, `/about`, `/blog` (the named index `blog/(blog).gsx`), `/counter`,
`/learn`, `/learn/counter` and `/learn/article`. The `learn.gsx` file wraps its
matching directory. The nested article template requires typed `title`
frontmatter from its Markdown page; missing metadata fails the build.
Static routes omit browser Wasm; the counter resumes its native-rendered state.
The filesystem-site slice supports synchronous GSX/Markdown routes, matched
Children layouts and one shared stylesheet. Dynamic paths, server functions and
streaming are outside this sample. Navigation loads a complete document; it
does not retain a layout instance across pages.
````


**`routes/learn.gsx`**

```gsx
fn Layout(children: Children) {
    return (
        <section class="learn-shell">
            <p class="eyebrow">Learn</p>
            <nav>
                <a href="/learn">Overview</a>
                <a href="/learn/counter">Counter</a>
                <a href="/learn/article">Article</a>
            </nav>
            {children}
        </section>
    );
}
```


**`routes/learn/(learn).gsx`**

```gsx
fn Page() {
    return (
        <main>
            <h1>Filesystem site</h1>
            <p>This page is wrapped by a named filesystem layout.</p>
        </main>
    );
}
```


**`routes/learn/counter.gsx`**

```gsx
fn Page() {
    signal count = 0;
    return (
        <main>
            <h1>Layout counter</h1>
            <p>Count: {count}</p>
            <button onClick={() => count++}>Increment</button>
        </main>
    );
}
```


**`routes/learn/article.gsx`**

```gsx
struct ArticleMeta { title: string }

fn Layout(children: Children, page: ArticleMeta) {
    return (
        <article>
            <h1>{page.title}</h1>
            {children}
        </article>
    );
}
```


**`routes/learn/article/(article).md`**

```markdown
---
title: A Markdown article
---

This page is Markdown rendered through the filesystem layout chain.
```
<!-- /gandr:example -->

Static route files include `routes/index.gsx`, named indexes such as
`routes/blog/(blog).gsx`, and ordinary named files such as
`routes/about.gsx`. Shared components are authored in `components.gsx`.
Interactive pages receive their own Wasm artifact; static pages are rendered
without a browser bootstrap module. The output tree can be copied and run
from another directory because generated asset paths are relative to it.

Synchronous GSX routes and Markdown pages can use the same matched layouts
as the documentation site. A sibling `learn.gsx` wraps `learn/`; Children
layouts compose outer to inner, and a Markdown template can require typed
frontmatter. See [layouts](layouts.md). Missing required metadata
fails the build. This profile excludes dynamic parameters, RPC/server-function
routes, streaming SSR and route-specific stylesheet composition.

## Export a static website

For the filesystem-site profile, run [`gandr export PROJECT`](../../reference/compiler.md#build-and-check) (or
`scripts/gandr export PROJECT` in a contributor checkout). It builds the current
routes and writes `PROJECT/build/gandr/static` for a plain static host.
Each URL becomes an `index.html` file at its matching path. Interactive pages
include their native-rendered state and matching Wasm; static pages omit the
browser bootstrap.

The exported HTML uses the same document renderer as native request-time
rendering. Export stages a fresh tree before replacing the previous one, so a
removed route disappears and a failed build leaves the last export available.
Deploy the complete static directory, including its CSS, bridge and Wasm
assets. The export supports the synchronous routes described above; it does
not mix static and request-only routes in one deployment.

## Reuse unchanged site builds

Filesystem sites reuse unchanged page Wasm and native executables when the
generated code, imported packages, staged host files and toolchain match the
saved input key. Each saved output is checked too. Changing an output causes
it to be rebuilt. GSX generation and checking still run conservatively.

For this profile, `build/gandr/build-report.json` records the native host as
`nativeHost: "built"` or `"reused"`, with a cache reason such as `cache-hit`,
`inputs-changed` or `output-changed`. The `native` field remains the executable
path. These are reuse decisions, not build-speed measurements.

## Clicks while Wasm loads

The native consumer hosts can retain supported button clicks while their Wasm
module loads. Once the state image is accepted, the ordinary event dispatcher
replays them in order with a commit between events. A slow download therefore
does not turn three counter clicks into one. Retired or changed targets are
discarded.

This bounded path starts after the browser bridge loads and keeps up to 32 plain
static-button clicks. Forms, text/input events, links and keyed/generation-scoped
controls are outside it. It does not capture clicks before host JavaScript has
started, and it does not enable partial activation of a streaming page.
