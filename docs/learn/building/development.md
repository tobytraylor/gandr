---
title: "Development workflow / Gandr"
description: "Create and build an external Gandr starter with the Goose developer command."
eyebrow: "BUILDING APPS"
---

# Application development

Create a small project, check its source, and run native rendering with browser Wasm resumption.

## Create and check a project

Use the installed `gandr` command described in [Quick start](../quick-start.md):

```sh
gandr new hello-gandr
cd hello-gandr
gandr check
gandr build
gandr dev
```

Open the alternate development port, `http://localhost:5590/`. Stop this process before starting another app on that port. `doctor` checks local toolchain prerequisites; `check` also checks the actual GSX and generated Goose source.

For structured feedback from a resumable app or filesystem site's root, use
[`gandr check --diagnostics json`](../../reference/compiler.md#build-and-check). A successful check is quiet; source errors
include the compiler's code, authored location and repair link when available.
Generated Goose validation still runs. Filesystem sites validate discovered
pages and their shared/layout inputs without replacing published output.
Native failures in authored project-local Goose helpers include that file and
line, with an explicit hint when no token column is available. Generated or
toolchain-only failures retain their details without an invented GSX location.

### Build output and project-local tools

Interactive builds show a compact progress display on stderr when stderr is a
terminal with a known width. The display advances through the build stages and
uses color when available. `NO_COLOR=1` keeps the redraw without ANSI color;
`TERM=dumb` and redirected stderr use the plain, non-redrawing output path.
Standard output remains suitable for scripts, and `gandr plan` and JSON
diagnostics remain plain data. A failed build leaves the detailed command
output in `build/gandr/build-output.log` while the terminal summary points to
that file.

Gandr does not load a project `.env` file or install tools into the project.
The SDK is selected from the per-user `~/.gandr/env` installation, and a
project `.gandr-version` selects the installed SDK version. If you use
[direnv](https://direnv.net/), a project `.envrc` can expose the selected SDK
and project-local tools in the usual shell environment, for example:

```sh
source ~/.gandr/env
PATH_add bin
```

Goose tools can be built into that project-local `bin/` directory explicitly:

```sh
mkdir -p bin
goose build tools/codegen.goose -o bin/codegen
```

Goose can resolve Git-ref or local source packages and reuse its shared
`GOOSE_HOME` cache, but it does not provide an npm-style executable install or
automatic `bin/` exposure. This is ordinary inherited environment setup, not a
Gandr dotenv loader. Automated tool declarations and build-plugin lifecycle
are future work under [B110](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B110.md). Keep `.envrc` reviewable
and do not commit credentials or machine-specific absolute paths.

The starter copies the [actual minimal component](../../../examples/reactivity/Minimal.gsx). The generated executable `build.goose` selects the supported resumable profile and entry file. Authored app code stays in `src/App.gsx`; the native host, browser bridge and tool artifacts are generated under `build/gandr`. No Git repository is initialized.

## Configuring builds

Run [`gandr build`](../../reference/compiler.md#build-and-check) from the project directory. Configuration is optional for a
single-root app: with neither `build.goose` nor legacy `gandr.json`, Gandr uses
these defaults:

| Setting | Default |
| --- | --- |
| Profile | `resumable` |
| Entry source | `src/App.gsx`, declaring `fn App()` |
| Generated output | `build/gandr/` |
| Stylesheet | Root `app.css`, when present |

[`gandr check`](../../reference/compiler.md#build-and-check), `gandr plan` and [`gandr dev`](../../reference/compiler.md#build-and-check) use the same selection. No
configuration file is generated on your behalf. A missing `src/App.gsx` reports
that entry and asks you to create it or supply a build definition; Gandr does
not guess another source or search parent directories.

### Override the defaults with build.goose

Add `build.goose` at the project root when you need a different entry or profile.
It is ordinary executable Goose. The CLI creates `build/gandr/`, runs the file
from the project root, and reads its selection:

```goose
import std;
import os;

fn main() {
    assert(write_file_atomic("build/gandr/build-selection",
        "profile=resumable\nentry=src/Main.gsx\n"));
}
```

The selected source still declares `fn App()`. Paths are relative to the project
root. The entry must exist and must not use absolute paths, backslashes or `..`.
The output location remains `build/gandr/`; it is not an arbitrary setting.

`build.goose` takes precedence over everything else. Without it, an existing
legacy `gandr.json` is read; only when both files are absent are the built-in
defaults selected. Invalid configuration fails with its diagnostic instead of
falling back silently. New overrides should use `build.goose`.

### Select a filesystem site

For a multi-page site, use `profile=filesystem-site`, `routes=routes` and
`shared=components.gsx` instead of `entry`. The actual configuration and route
sources appear in [Build a filesystem site](#build-a-filesystem-site) below.
The selection also accepts `css` for the site stylesheet and repeated
`prerender=/path` lines (or `prerender=*`) for rendering selection. The `inputs`
and `host` fields serve generated compiler inputs and a custom native host;
ordinary starter projects do not need them. These file/directory paths must be
safe project-relative paths, and routes/shared inputs must exist.

Use `gandr plan` to inspect the chosen profile, configuration identity, inputs
and stages. It does not build the application, but an authored `build.goose`
**is executed**, so inspect an unfamiliar project before running it. Without a
configuration file, the plan reports `config=builtin`.

Current `build.goose` execution is trusted application code, not a sandbox.
It inherits the process environment and may invoke native build logic. The
proposed restricted build/task model is tracked in B110; declaring input/output
paths alone would not enforce filesystem or network isolation. Package
installation must stay separate: no package-provided lifecycle hooks,
automatic builds/generators or executable version probes. Explicit build/run
operations are later trust boundaries. A direnv `.envrc` is also executable
shell code authorized separately with `direnv allow`; dependency installation
must not automatically trust it.


### Choose a deployment environment

The application profile and deployment environment answer different questions.
`resumable` selects a single application root; `filesystem-site` selects routed
pages. Neither value selects Cloudflare, a server-Wasm ABI or a production
process manager.

| What you want | Available workflow | Boundary |
| --- | --- | --- |
| Native app/server output | [`gandr build`](../../reference/compiler.md#build-and-check) | Builds a native executable plus matching browser assets for the selected toolchain/host. Deploy the whole required output tree, not just the executable. Configure process supervision, network exposure, secrets and storage for your host. |
| A static filesystem site | [`gandr build`](../../reference/compiler.md#build-and-check), then [`gandr export`](../../reference/compiler.md#build-and-check) in a filesystem-site project | Publishes HTML and browser assets under `build/gandr/static/`. Upload that tree with your static hosting provider's tools. There is no Gandr server at request time. |
| Cloudflare static hosting | The filesystem-site export above, then provider-specific static asset setup | An exported static site does not acquire server actions, a database or a Worker backend automatically. |
| Cloudflare Worker backend | Existing website-specific composition in `website/cloudflare/` | A reusable low-level adapter exists, but general consumer target configuration is not implemented. There is no [`gandr build --target cloudflare`](../../reference/compiler.md#build-and-check) command. |
| Other server-side Wasm hosts | Design work | An explicit host ABI, imports, capabilities and packaging contract are still needed. Browser Wasm is not a portable server artifact. |

For example, the supported static-site preparation is:

```sh
gandr new my-site --template=filesystem-site
cd my-site
gandr build
gandr export
```

The final directory is `my-site/build/gandr/static/`. Provider credentials and
upload/deployment commands remain outside this build. For the existing Gandr
website's Worker assembly, follow its
[Cloudflare contributor instructions](../../contributing/development.md#cloudflare-publication)
and [adapter limits](rendering.md#cloudflare-hosting).
Those instructions are specific to that composition, not a deployment recipe
for an arbitrary starter. The remaining consumer contract is tracked in
[B027](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B027.md) and
[deployment environments](https://github.com/tobytraylor/gandr/blob/main/docs/design/deployment-environments.md).

### Include an extension

An extension can be ordinary reusable source, a source/asset generator, a
host adapter, or a combination. Importing runtime source and scheduling a build
tool are separate operations. There is no extension registry, `gandr add`
command, generic `extensions` configuration field or public lifecycle-hook API.

The supported scaffold shortcut is:

```sh
gandr new my-app --template=minimal --with ui
cd my-app
gandr build
```

This copies the bounded Button source, a caller-owned example and CSS into the
new project. `src/App.gsx` imports its local `ui` module, so the regular build
resolves it without a plugin. This is a creation-time overlay, not a package
installer for an existing app or an installation of the full UI library.

For an existing application, bring in compatible GSX/Goose source through the
supported relative imports and include its styles in `app.css`. Check the
extension's guide for supported signatures and target capabilities. The
full [UI package](../../extensions/ui/guide.md) also demonstrates explicit
compiler `--include` inputs; those are low-level compiler arguments, not new
fields accepted by `build.goose`.

Generators such as [internationalization](../../extensions/i18n/guide.md) and
[search](../../extensions/search/guide.md) currently have package-specific
build tools. Follow their documented preparation and import the generated
outputs explicitly. A Goose build definition can run preparation code, but
that does not register a versioned extension task or automatically add its
external inputs and outputs to Gandr's cache/watch graph. Package-specific
Python tooling in this checkout is not a requirement of an ordinary starter.

### Author an extension for others

Today an extension author can distribute source, CSS/assets and documented
tool entry points. There is no installable build-plugin protocol to implement
yet. State the following contract in the extension's README:

| Area | What consumers need |
| --- | --- |
| Source API | Real import/include paths, typed public components/functions, and one runnable consumer example. Avoid requiring edits to Gandr compiler internals. |
| Compatibility | Supported Gandr/Goose versions and compilation profiles; distinguish native, browser and Worker support. |
| Capabilities | Required host imports, native libraries, filesystem/network access and secrets. Keep server-only dependencies out of browser code; unavailable capabilities must fail clearly. |
| Generated work | Exact preparation command, tool version, input files/options and generated output paths. Explain ordering, cleanup and which imports consume those outputs. |
| Runtime ownership | Who owns state, callbacks, tasks and DOM; how cancellation/disposal works where applicable. Ordinary UI components use the existing typed callback/Children model. |
| Distribution | License/attribution, source and asset inventory, required external tools, and a focused check of the advertised consumer path. |

For future automatic build integration, we still need a versioned task contract
covering declared inputs/outputs, dependency ordering, target capabilities,
cache invalidation, failed-build retention and coherent publication. These are
requirements under [B110](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B110.md), not an already accepted
manifest schema. Prefer source imports when no generation step is needed;
do not make every extension a build plugin.

## Native rendering and browser state

The native Goose host renders the initial page and state image. Browser Wasm resumes that image and handles signal updates through the generic browser bridge. The Goose-written executor owns the application build and stage cache. Application development does not need Python or Node.

This starter is a bounded synchronous profile. It does not establish general application imports, dynamic routing, async UI boundaries, database support or production deployment.

For editor feedback, [`gandr lsp`](../../reference/editor.md) exposes the compiler-owned GSX language
server over stdio. The current source compiler supplies bounded diagnostics,
component completion/Outline/hover and selected definition/reference queries
through its real parser/import/lowering path. Unsupported positions receive no
invented target, and completion reports truncation. Async analysis needs the
same explicit [profile inputs](../../reference/editor.md#async-profile-inputs)
as compilation. Consult the [editor reference](../../reference/editor.md#current-analysis-profile)
for query and SDK-version limits; general workspace indexing, rename and
semantic tokens remain open.

## Rebuild what changed

The build reports four stages: GSX, Wasm, native host and assets. Content and output hashes let unchanged stages reuse their artifacts. Editing the component rebuilds dependent targets; editing `app.css` rebuilds the asset stage. Generated framework files stay out of authored source.

`build/gandr/build-report.json` records each stage as `built` or `reused`, with a reason: `cache-hit`, `no-cache-marker`, `missing-output`, `inputs-changed` or `output-changed`. These reasons describe the checked stage inputs and artifacts; they do not identify a single changed source line.

After a successful build, validated compiler dependencies identify the imported
GSX and Goose files. Editing an imported file invalidates its dependent stages;
an unrelated unimported source can reuse them. Missing or stale dependency
metadata falls back to the complete source tree until a fresh build succeeds.
Package directory membership and toolchain inputs remain conservatively tracked. See [shared GSX modules](modules.md)
for source reuse and dependency tracking. This is not
incremental compilation of individual C functions. An invalid check fails before
replacing the running app's output.

## Watch a normal application

Run [`gandr dev`](../../reference/compiler.md#build-and-check) with `--watch`:

```sh
gandr dev --watch
```

This works with the minimal starter and the filesystem-site starter. The native
Goose coordinator polls authored files and known compiler dependencies, batches
nearby edits, and runs one build at a time. Generated `build/` files do not
trigger another build. With no changes, it does not invoke the compilers.

A routed app builds pages on demand in watch mode. Opening a page requests its
server renderer and browser code; edits automatically refresh that open page.
An unopened page can stay unbuilt, including after its inputs change. Shared
component or imported-helper changes invalidate dependent pages, which rebuild
when requested. Unchanged outputs preserve the open page's state. In filesystem-site watch builds, the native
server loads changed route modules while it keeps running. Host or SDK changes
can still require a server rebuild. Production builds link the combined route
bundle. The cache
checks source content and generated output bytes, rather than relying on file
modification times.

Restart the watcher when switching between the filesystem-site and single-root
build profiles.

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
GANDR_DEV_STATE=1 gandr dev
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
        <SiteLinks />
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
        <SiteLinks />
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
        <SiteLinks />
        <h1>Blog</h1>
    </main>
    ;
}
```


**`routes/counter.gsx`**

```gsx
fn CounterReadout(count: i64) {
    return <p data-count={count}>{count}</p>;
}

fn CounterDouble(doubled: i64) {
    return <p data-doubled={doubled}>Doubled value: {doubled}</p>;
}

fn CounterActions<onIncrement: fn(), onDecrement: fn(), onReset: fn()>(canDecrement: bool) {
    return (
        <div role="group" class="counter-actions" aria-label="Counter controls">
            <button onClick={() => onIncrement()}>Increment</button>
            <button disabled={canDecrement == false} onClick={() => onDecrement()}>Decrement</button>
            <button onClick={() => onReset()}>Reset</button>
        </div>
    );
}

fn Page() {
    signal count = 0;
    signal doubled = count * 2;

    fn increment() { count++; }
    fn decrement() { count--; }
    fn reset() { count = 0; }

    return (
        <main>
            <h1>Counter</h1>
            <p><a href="/">Back home</a></p>
            <CounterReadout count={count} />
            <CounterDouble doubled={doubled} />
            <CounterActions
                canDecrement={count > 0}
                onIncrement={increment}
                onDecrement={decrement}
                onReset={reset}
            />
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

fn SiteLinks() {
    return (
        <nav class="site-links" aria-label="Site navigation">
            <a href="/">Home</a>
            <a href="/counter">Counter</a>
            <a href="/learn">Learn</a>
            <a href="/about">About</a>
            <a href="/blog">Blog</a>
        </nav>
    );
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
.keyed-counters__controls {
    display: flex;
    flex-wrap: wrap;
    gap: 0.6rem;
    margin: 1rem 0;
}
.keyed-counters__controls button:disabled {
    cursor: not-allowed;
    opacity: 0.55;
}
.keyed-counters__list {
    display: grid;
    gap: 0.75rem;
    padding: 0;
    list-style: none;
}
.keyed-counters__row {
    display: grid;
    grid-template-columns: repeat(4, minmax(0, 1fr));
    gap: 0.5rem 1rem;
    align-items: center;
    padding: 0.75rem 1rem;
    border: 1px solid #d4d4d4;
    border-radius: 0.5rem;
    background: #fff;
}
.keyed-counters__row button {
    grid-column: 1 / -1;
    justify-self: start;
}
.site-links {
    display: flex;
    flex-wrap: wrap;
    gap: 0.75rem 1rem;
    align-items: center;
    margin-bottom: 1rem;
}
.site-links a:focus-visible,
.learn-shell > nav a:focus-visible,
.counter-actions button:focus-visible,
.keyed-counters__controls button:focus-visible,
.keyed-counters__row button:focus-visible {
    outline: 3px solid #2368d1;
    outline-offset: 2px;
}
.counter-actions {
    display: flex;
    flex-wrap: wrap;
    gap: 0.6rem;
    margin: 1rem 0;
}
@media (max-width: 42rem) {
    .keyed-counters__row {
        grid-template-columns: repeat(2, minmax(0, 1fr));
    }
    .keyed-counters__row button {
        grid-column: 1 / -1;
        width: 100%;
    }
}
```


**`README.md`**

````markdown
# Filesystem-site sample

A complete seven-route Gandr project with shared GSX, nested layouts, typed
Markdown, one stylesheet and interactive counters. Build configuration is ordinary Goose in `build.goose`.

With Gandr installed:

```sh
gandr check
gandr build
gandr export
gandr dev
```

From the framework checkout, enter `examples/apps/filesystem-site` first.
The build output is `build/gandr` inside this project.
Run its native executable with that directory as the working directory. Copy
the whole output tree to relocate it; copying only the executable omits assets.

`gandr export` writes a clean static site under `build/gandr/static`. Serve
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
streaming are outside this sample. Navigation loads a complete document; it does
not retain a layout instance across pages.

## Try the counters

Open `/counter` to see a parent-owned `count` signal and a readonly
`doubled` value passed to pure typed children. The controls use compile-time
typed callback arguments for increment, decrement and reset.

The independent `/learn/counter` route gives each keyed row a local `count`
seeded with `untrack(user.start)`. Updating that readonly seed prop changes
the seed while the row's count persists; reversing rows keeps state, while
removing and reinserting a key starts a fresh lifetime.
````


**`routes/learn.gsx`**

```gsx
fn Layout(children: Children) {
    return (
        <section class="learn-shell">
            <SiteLinks />
            <p class="eyebrow">Learn</p>
            <nav aria-label="Learn section navigation">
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
struct User { id: i64, start: i64 }

fn userKey(user: User) -> i64 {
    return user.id;
}

fn CounterRow(user: User) {
    signal count = untrack(user.start);
    signal doubled = count * 2;

    return (
        <li class="keyed-counters__row" title={user.id}>
            <strong>Counter {user.id}</strong>
            <span>Seed: {user.start}</span>
            <span>Count: {count}</span>
            <span>Doubled: {doubled}</span>
            <button onClick={() => count++}>Increment row</button>
        </li>
    );
}

fn Page() {
    signal users = [
        User { id: 1, start: 10 },
        User { id: 2, start: 20 },
    ];

    return (
        <main class="keyed-counters">
            <h1>Layout counter</h1>
            <p>Each keyed row keeps its local count when reordered; reinserting a key starts a fresh lifetime.</p>
            <div class="keyed-counters__controls" role="group" aria-label="Counter row controls">
                <button disabled={users.len != 2} onClick={() => users = [users[1], users[0]]}>Reverse rows</button>
                <button disabled={users.len != 2} onClick={() => users = [users[1]]}>Remove first</button>
                <button
                    disabled={users.len != 2}
                    onClick={() => users = [
                        User { id: users[0].id, start: users[0].start + 1 },
                        users[1]
                    ]}
                >Update first seed</button>
                <button
                    disabled={users.len != 1}
                    onClick={() => users = [
                        users[0],
                        users[0].id == 1
                            ? User { id: 2, start: 200 }
                            : User { id: 1, start: 100 }
                    ]}
                >Reinsert removed</button>
            </div>
            <ul class="keyed-counters__list">
                <For each={users} keyed={userKey}>
                    {user => <CounterRow user={user} />}
                </For>
            </ul>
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

From a filesystem-site project's directory, run [`gandr export`](../../reference/compiler.md#build-and-check). It builds the current
routes and writes `build/gandr/static` for a plain static host.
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
