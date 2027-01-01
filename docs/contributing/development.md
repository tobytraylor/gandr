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

## Replay the async-row regression

From the repository root, run the focused compiler and Chromium check:

```sh
python3 tests/async_collection_rows.py
```

Replay only the saved timeline against that compiled client:

```sh
node tests/async_collection_rows.mjs --replay tests/fixtures/async-row-reinsert.json
```

The fixture sets the browser clock and supplies mocked responses. It removes
a row, reinserts the same key, then delivers the old response. The new row
stays loading until its own request finishes. The report at
`build/async-collection-rows/temporal-replay.json` records row generations,
request tickets, acceptance, the visible result and the first failed
assertion. Pass a report to the same command to rerun its steps. Manual replays
write a separate report and print its path. A failed check saves a fresh report
and prints the command to replay it, so earlier evidence remains available.
The full browser check also runs three generated variants that deliver the
retired reply before reinsertion, after the fresh reply is accepted but
before publication, and after the fresh result is visible. Each variant
writes its own replay report in the same directory.

## Watch website changes

```sh
make setup-website  # Once: pinned, wheel-only Python contributor dependency
make dev
```

`make dev` uses `.tools/website-python` after setup. This environment contains
doit for generator preparation/planning dependencies; application SDK builds do
not require it. Unchanged examples, feature/roadmap data, Source navigation,
planner bootstrap, sitemap and include selection are skipped during watch.
Normal builds keep their complete checks.
Setup verifies the pinned wheel hash and performs no package build/install hooks
or bytecode compilation. It does not run generator tasks.

After prerequisites have already been prepared:

```sh
make dev ARGS="--prepared"
```

The website producer exports content, layouts and checked example sources into
`build/website-source`. On startup the supervisor waits for the first export
before starting the ordinary native Gandr watcher. If another export arrives
during native discovery, the watcher retries against the completed export
before starting the server. It allows up to ten seconds for a pending export
to complete. The watcher compiles requested pages from the generated project.
Navigation resolves its route once. The browser's status endpoint uses the
same readiness logic and serializes the result for polling.
While a linked page builds, the browser keeps the current page visible under
a dim overlay with a spinner.
Features and Roadmap catalog source is captured with each page and shown in
its Source panel. The native watch host can stay running across catalog edits.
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

## Cloudflare publication

This section is for publishing Gandr's documentation website, not deploying an
application with the installed SDK. The site has a native renderer locally,
prebuilt HTML and browser assets in Cloudflare Static Assets, and a Goose server
Wasm module for backend interactions. See [rendering and resumption](../learn/building/rendering.md#cloudflare-hosting)
for the delivery model and supported scope.

Start with the prepared, running website above. Its generated project normally
lives at `build/website-source`; a development session can select another project
with its `--project` argument. `build/website-dev/coordinator.json` records the
active project. Pass that actual project path to the exporter.
After editing, wait for the watcher to report `build published` before exporting.
It deliberately keeps the previous host serving while a replacement builds.

Build the server Wasm and capture the local website on port 5575:

```sh
python3 website/cloudflare/build.py
python3 website/cloudflare/export.py --project build/website-source
node tests/cloudflare_server.mjs
```

The exporter captures actual completed pages and linked browser assets, including
dependencies referenced by JavaScript and inline modules. It includes the exact
published benchmark-data allowlist and license notices, strips development
scripts and marks native-only previews Code-only. Missing dependencies or a
changed compiler generation prevent promotion. The report under
`build/cloudflare/export-report.json` lists exact file bytes and hashes.

Backend API calls, action diagnostics and live streaming pages stay outside the
static page tree. Static files are asset-first; only those backend paths run the
Worker. The server Wasm reuses generated Goose dispatchers and the existing task
and stream runtimes. The native SQLite and password-hashing capabilities are not
part of this Worker build.

Use Wrangler's local runtime on the reserved alternate ports:

```sh
wrangler dev --config website/cloudflare/wrangler.jsonc --ip 127.0.0.1 --port 5590 --inspector-port 5599
```

In another terminal, check real backend behavior and browser interaction before
verifying the exact publication inputs:

```sh
GANDR_CLOUDFLARE_ORIGIN=http://127.0.0.1:5590 node tests/cloudflare_server.mjs
GANDR_CLOUDFLARE_ORIGIN=http://127.0.0.1:5590 node tests/cloudflare_website.mjs
python3 website/cloudflare/verify.py
wrangler deploy --config website/cloudflare/wrangler.jsonc --dry-run
```

The live publication command is `wrangler deploy --config website/cloudflare/wrangler.jsonc`.
It uses the authenticated Cloudflare account and the domain configured in that
file. Deployment changes the public website; the dry run only prepares the bundle.
After publishing, rerun the HTTP and browser checks with
`GANDR_CLOUDFLARE_ORIGIN=https://gandr.dev`.

Python, Node, Playwright and Wrangler are contributor/deployment tools here.
They are not added to an installed Gandr application's build or server runtime.
The Worker uses JavaScript only for host integration; application behavior runs
in Goose Wasm. See [the roadmap](https://gandr.dev/roadmap) for general application
adapter packaging, provider bindings and the remaining storage/auth work.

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
See [incremental builds](/roadmap) for the remaining incremental-build work.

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
