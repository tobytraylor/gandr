---
title: "Development workflow / Gandr"
description: "Check, build and run an application with the installed Gandr CLI."
eyebrow: "BUILDING APPS"
---

# Application development

## Create and check a project

After [installing Gandr](../quick-start.md), run:

```sh
gandr new hello-gandr
cd hello-gandr
gandr check
gandr dev --watch
```

Open [localhost:5590](http://localhost:5590/). Edit [`src/App.gsx`](../../../examples/reactivity/Minimal.gsx)
and save. Press Ctrl-C to stop the server and its watcher.

## Watch a normal application

Run the watcher from the project root. The minimal starter rebuilds after a
source edit. A filesystem site builds requested routes on demand. When you
follow a link to a page that needs a build, the current page stays visible
under a dim overlay with a spinner. An initial visit that needs a build
shows a dark loading screen. In a filesystem site, a file-change notification
queues builds for open tabs as soon as inputs settle. Each tab reloads when
its new revision is ready. Unopened routes still build on demand. A failed
build leaves the last successful page visible.

Ordinary code reloads reset application state. For the compiler service,
dependency tracking and cache behavior, see the
[compiler reference](../../reference/compiler.md#development-watch).

## Change CSS without resetting state

If `app.css` exists when the dev session starts, edit it to replace the loaded
stylesheet while keeping the current DOM, signal values and Wasm instance.

## Replace a scalar root during development

For a synchronous single-root app, opt in with:

```sh
GANDR_DEV_STATE=1 gandr dev
```

A successful rebuild transfers matching root `i64` and `bool` source signals
by name and type. Derived values recompute, and new signals use their defaults.
This mode only transfers those scalar values. See the
[rebuild example](../../../examples/development-reload/src/App.gsx) for the source
used to check edits and failed builds.

## Configuring builds

The default app uses `src/App.gsx` with `fn App()` and writes to
`build/gandr/`. Use [application configuration](configuration.md) to select
another entry, a filesystem site, or prerendered routes. The CLI executes
an authored `build.goose`; inspect unfamiliar build code before running it.

## Build a filesystem site

```sh
gandr new my-site --template=filesystem-site
cd my-site
gandr dev --watch
```

Open the [filesystem-site sample](/samples/filesystem-site) to run it and inspect
the routes, shared component, stylesheet and executable build configuration.

## Choose a deployment environment

Run [`gandr build`](../../reference/compiler.md#build-and-check) for native
server output. In a filesystem-site project, run
[`gandr export`](../../reference/compiler.md#build-and-check) to generate HTML
and assets under `build/gandr/static/`. Upload that directory as a unit.
See [rendering modes](rendering.md) for static, server-rendered and mixed
delivery, including the existing Cloudflare website setup.

## Include an extension

Use `gandr new my-app --with ui` to copy the supported UI starter sources into
a new app. For an existing app, import compatible source and include its CSS
using the [UI guide](../../extensions/ui/guide.md). Extensions with generators,
such as [internationalization](../../extensions/i18n/guide.md) and
[search](../../extensions/search/guide.md), document their own build steps.

## Editor support

The [editor reference](../../reference/editor.md) covers the VS Code extension,
formatting and language server. On the command line,
[`gandr check --diagnostics json`](../../reference/compiler.md#build-and-check)
reports machine-readable source errors. Read `build/gandr/build-output.log` for
failed build output and `build/gandr/build-report.json` for which stages rebuilt
or reused their artifacts.
