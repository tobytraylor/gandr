---
title: "Building Gandr and the website / Contributing"
description: "Set up the framework checkout, run the documentation website and build a local SDK."
eyebrow: "CONTRIBUTING"
---

# Building Gandr and the website

This guide is for contributors changing Gandr or its documentation website.
To build your own application with an installed SDK, use
[Quick start](../learn/quick-start.md) instead.

## Prepare the checkout

Run these commands from the Gandr repository root. The pinned setup targets
Linux x86_64 and requires Bash, a C toolchain with its assembler and linker,
Python 3, pkg-config and libuv development files. The toolchain script installs
the matched Goose native and browser-Wasm tools.

```sh
bash scripts/install-toolchain.sh
make build
make run
```

Open [localhost:5575](http://localhost:5575). Stop that listener before starting
another website development session on the same port. Page authoring lives in
`website/routes`, shared components in `website/components.gsx`, and articles
in `docs`. Generated outputs belong under `build/`.

## Watch website changes

```sh
make dev
```

After prerequisites have already been prepared:

```sh
make dev ARGS="--prepared"
```

The website producer exports content, layouts and checked example sources into
`build/website-source`. The ordinary native Gandr watcher compiles that project.
Route-only replacements keep the serving process running; changes to the host
can require replacement. A failed rebuild retains the previous running version.
CSS replacement keeps current browser state; an ordinary page reload resets it.

The producer is contributor tooling written in Python. Installed application
builds use native Goose tools and do not require this website pipeline.
Documentation fences are extracted during development. A development refresh
does not create a verification receipt; run the strict build before publication.
See [Writing documentation](documentation.md) for source-linked examples and
verification commands.

When executable demo or extension source changes, refresh its prepared inputs
before restarting the session:

```sh
python3 website/build.py --prepare-only
```

## Build a local SDK bundle

After preparing the pinned toolchain, generate a relocatable SDK:

```sh
python3 scripts/package-tool-dist.py
```

The result is `build/tool-dist`. It contains the native commands, framework
sources and matched Goose tools. It can be copied elsewhere; adding that
directory to PATH makes its `gandr` command available. From a checkout,
`scripts/gandr` launches the local contributor version instead.

## Safe tool bootstrap builds

The nine framework tool launchers share a content-checked native bootstrap.
Unchanged source, toolchain, command and output bytes reuse the existing tool;
backdated file edits still invalidate it. A per-output lock prevents competing
builds. Failed compilation, observed input changes or cancellation preserve the
previous executable, and interruption retires the compiler's owned processes.

This protects tool bootstrap publication. It does not provide a general import
graph, file watching, hot replacement or a transaction over every application
build output. Executable and cache metadata are separate atomic replacements.
See [incremental builds](../design/release-plan.md) for the remaining incremental-build work.

## Run the regression tests

Node is used for browser and tooling tests, not the application server runtime.
Install the test dependencies and browsers before running the full suite:

```sh
npm ci
npx playwright install chromium firefox
npm test
```

Use the capability’s focused checks while developing. Keep benchmark timings
separate from correctness tests and retain their provenance.
