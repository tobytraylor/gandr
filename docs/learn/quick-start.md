---
title: "Quick start / Gandr"
description: "Create and run an app with the local developer-preview bundle."
eyebrow: "GETTING STARTED"
---

# Quick start

Create a project, check its source, and run native rendering with browser Wasm.

## Use the developer-preview bundle

The current relocatable bundle targets Linux x64. It includes the pinned Goose
and Goose-to-Wasm compilers and Gandr commands. Application developers need Bash,
a native C toolchain with its assembler/linker, pkg-config and libuv development
files. Python and Node are not required to scaffold, check, build or run an app
with this bundle. There is no published release download yet.

Use the [Linux installer and project-version guide](installation.md) for the
one-line local-preview installer. It installs SDKs side by side, and new
projects retain their chosen version in `.gandr-version`. No public release
URL is available yet.

For a local checkout, contributors generate the bundle with
`python3 scripts/package-tool-dist.py` after installing the pinned toolchain.
The resulting directory is `build/tool-dist`; it can be copied to a different
location. Add that directory to your PATH, then run:

```sh
gandr doctor
gandr new /tmp/hello-gandr
gandr check /tmp/hello-gandr
gandr build /tmp/hello-gandr
gandr dev --watch /tmp/hello-gandr
```

Open [localhost:5590](http://127.0.0.1:5590). Stop the app before starting another
preview on that port. The starter writes ordinary `build.goose` configuration,
`src/App.gsx` and a Goose helper. The optional UI overlay also supplies `app.css`;
generated files live under `build/gandr`.
No Git repository is initialized. The [`gandr dev`](../reference/compiler.md#build-and-check) watch option rebuilds changed inputs and reloads the browser after success; a failed compilation keeps the previous app running. See the [development workflow](building/development.md#watch-a-normal-application).

## Choose options interactively

```sh
gandr new --interactive
```

Choose a directory, a template and, for the minimal starter, whether to include
the UI Button component. Confirm the summary before files are copied. PATH,
`--template` and `--with=ui` can fill answers in advance:

```sh
gandr new /tmp/hello-ui --interactive --with=ui
```

Ordinary commands keep their noninteractive behavior. Declining, cancelling,
invalid input or EOF creates no project. The [questionnaire source](../../packages/cli/scaffold_questions.goose)
shows the actual Goose implementation.

## Start with the optional Button component

The minimal starter can include the current UI Button package source:

```sh
gandr new /tmp/hello-ui --with=ui
gandr dev /tmp/hello-ui
```

This copies the actual Button component, styles and a small click-counter page.
Other extension choices are not wired into the CLI yet. Use `--template=filesystem-site` for the separate filesystem-routing
starter; its current scaffold does not accept `--with=ui`.

## Make your first change

Edit the application's `src/App.gsx`, then rebuild or use the supported
[development workflow](building/development.md). The minimal profile renders
on the native server and resumes the same state in browser Wasm. It is a bounded
synchronous starter, not the full set of experimental compiler profiles.

## Build Gandr's own website

Contributors working in the Gandr repository use these commands instead:

```sh
bash scripts/install-toolchain.sh
make build
make run
```

The documentation site runs at [localhost:5575](http://127.0.0.1:5575). These
contributor commands need the repository's build tools; they are separate from
the installed consumer workflow.

Read [Goose foundations](goose.md), then [reactivity](concepts/reactivity.md).
The [examples explorer](../../examples/README.md) shows the actual source and running
previews where available.
