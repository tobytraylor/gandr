# Gandr landing and documentation site

Pages are authored under [routes/](routes/index.gsx), each with `fn Page()`. [components.gsx](components.gsx) holds shared navigation, footer, home-page sections and documentation navigation. [site.css](site.css) supplies presentation; [server.goose](server.goose) supplies the native shell/source views and delegates page routing to generated Goose code.

| File | URL |
| --- | --- |
| `routes/index.gsx` | `/` |
| `../docs/learn/index.md` | `/learn` |
| `../docs/learn/routing.md` | `/learn/routing` |
| `routes/benchmarks/history.gsx` | `/benchmarks/history` |
| `routes/benchmarks/(benchmarks).gsx` | `/benchmarks` |
| `routes/optimizations.gsx` | `/optimizations` |
| `routes/roadmap.gsx` | `/roadmap` |
| `routes/features.gsx` | `/features` |
| `routes/learn/examples/index.gsx`, `routes/learn/examples/*.gsx` | `/learn/examples`, `/learn/examples/*` |
| `../docs/learn/leptos.md` | `/learn/leptos` |

Page titles and descriptions are authored directly with `Title` and `Meta` in the GSX route files. [Static head extraction](../docs/design/document-head.md) supports defaults/overrides and escaping; reactive head updates remain future work. There are no route JSON sidecars.

The [filesystem-routing contract](../docs/design/routing.md) covers index files, nested static pages, pathless directory groups, title metadata and explicit diagnostics for unsupported patterns. Add a route file and rebuild; no manual server page registration is needed. `Site.gsx` was split into the route files and shared components above.

From the repository root, after local setup:

```bash
make setup-website  # Once: install the pinned contributor task runner
make dev
```

Website watch uses doit0.37.0 from `.tools/website-python` to track documentation,
example displays, feature/roadmap data and Source navigation. It also skips
unchanged sitemap and declared include-selection work during export.
Example generators emit their symbol/module requirements; handwritten page/layout
providers are listed in `buildtools/page_dependencies.py`, and Markdown directives
declare embedded examples. No separate GSX include-discovery tool is built.
`make setup-website` installs only the hash-pinned
wheel, with no dependency hooks or source builds. Registered documentation and
snippet changes rerun extraction; unregistered prose edits skip it. Missing
generated targets trigger repair. Strict documentation verification remains a
separate publication step, and installed Gandr applications do not need Python
or doit.

This prepares the site once, then watches route/content dependencies. Markdown
prose and page edits compile only affected routes; CSS updates preserve live
state. The server continues serving the last good generation while building.
The native watcher starts after the producer's first export has finished.
Executable examples, compiler/runtime changes and edited code fences trigger
broader preparation. Dependency plans are cached per route, and fast builds
publish validated route/Source metadata without regenerating the production
native dispatcher. The watcher uses up to four page compiler processes by
default (`make dev ARGS="--jobs 2"`). See the
[development pipeline](../docs/design/website-watch.md).

For a full build without watching:

```bash
make build BOOTSTRAP_EXAMPLES=1
make run
```

Open `http://127.0.0.1:5575/` or `/learn/routing`. The live signals/example selector execute in Goose-generated Wasm through the existing generic browser host. Async sketches remain explicitly labeled. Static documentation pages use no Wasm. Compatible Docs links retain the left sidebar while loading native-rendered articles and matching Wasm; other links use ordinary document navigation. Dynamic params, typed URL state and general persistent application layouts remain future work.

`/source` shows the home route. `/source/components`, `/source/docs`, `/source/server` and `/source/readme` expose escaped checked-in source through explicit routes. The site requires no external fonts, remote images or syntax-highlighting library; its starter logo is served locally. Literal `language-gsx` code examples are highlighted at compile time by the [Goose lexer](../packages/formatting/README.md); native source views use the same lexer, including Goose/GSX fences in raw Markdown. Shell snippets stay plain text.

The build scans routes on every invocation and reuses unchanged page code after checking input/output hashes. Page edits rebuild that page, shared component edits rebuild including pages, and metadata edits rebuild their containing GSX page. Generated files live in `build/site_routes/`; interactive Wasm modules live in `build/public/pages/` and are served through generated `/_pages/` URLs. A normal build relinks the native server to publish a changed route table. The development watcher publishes per-page snapshots instead, avoiding that relink for ordinary page edits.

The [example explorer](examples/README.md) at `/learn/examples` has a grouped tree sidebar, highlighted real source and GSX/Wasm Code/Preview controls. [examples/catalog.goose](examples/catalog.goose) owns the entries; [tools/examples.goose](../tools/examples.goose) reads their source and generates display components into `build/site-examples/`. Native/Wasm demos run in same-origin preview frames; runtime-only fixtures are explicitly labeled. Adding/updating the catalog and its verification is part of landing a capability. The site tests execute the previews rather than only checking that the frames load.

Run `npm test -- --site-only` after building. [58 site checks](../results/site-checks.json) cover native responses, routes/assets/titles, real state, Chromium/Firefox, static pages without Wasm, exact source text, activation, keyboard navigation, 320–1440px layouts, exact benchmark downloads, release-checklist integrity and the live example explorer. [23 routing checks](../results/route-checks.json) exercise discovery, collisions, normalization and incremental builds. Additional compiler and lexer checks cover shared-file diagnostics and safe formatting.

Benchmark layout fragments are authored in [benchmarks/](benchmarks/); validated run data is embedded into those GSX templates during a project-site build. [The integration contract](../docs/design/framework-benchmark.md) describes on-demand runs, provenance, result validation and publishing. Generated files in `build/benchmark-site` are outputs. Custom router test builds do not rewrite this site's result index. Rebuild/restart the native server after recording a run to publish the new static snapshot; no performance runner executes as a page request or normal site test.

[Desktop preview](../results/site-chromium-desktop.png) · [Mobile preview](../results/site-chromium-mobile.png)

The landing module is approximately 30.9 KB raw / 16.5 KB gzip, excluding host/CSS/HTML/state. Exact sizes are recorded in the site report. The development port is **5575**, inside our verified 5575–5599 reservation; see [port allocation](../docs/design/ports.md).

The `/benchmarks` page presents the latest complete same-run six-framework matrix, including Gandr ranks; `/benchmarks/history` keeps detailed history, earlier comparison groups and raw downloads. The original Solid/Leptos/Gandr run remains immutable.

`/roadmap` is the public full-stack release checklist, authored in [routes/roadmap.gsx](routes/roadmap.gsx). It holds the canonical R01–R24 statuses/acceptance text and links to the [release decisions](../docs/design/release-plan.md) and [implementation backlog](../docs/design/burndown.md). Developer preview first and a browser-persistent ToDo first application are agreed; broader preview criteria remain proposals. [Desktop](../results/roadmap-chromium-desktop.png) and [mobile](../results/roadmap-chromium-mobile.png) previews are stored with site evidence.

`/learn/leptos` compares implementation tradeoffs, benchmark-specific representations, framework scope and official Leptos guidance. `/optimizations` separates completed mechanisms, measured dirty-row benefits and dense-update costs and ordered future investigations. The shared `CompletedOptimizations` and `DirtyRowResults` components preserve the history shown on `/benchmarks`. The generated `BenchmarkPlannedWork` component uses pending canonical roadmap statuses and benchmark visibility metadata, including separately labeled proposals and later research; both pages link directly to each backlog item. Later development changes are not attributed to an older archived matrix.

## Checked sources and Goose introduction

The website build first runs the [Goose documentation checker](../docs/design/documentation-testing.md). Shared examples in `website/snippets/` supply the code views; the landing Counter is also compiled from that same file. `/learn#goose-start` introduces ordinary Goose through three source-backed native programs with verified output and credit to Goose by example. The shared catalog supplies teaching entries under Learn and complete applications under Samples, with live previews where supported. Three ordinary Goose examples show build-verified terminal Output. A failed code/output check prevents publication of new snippet components.

## Markdown content and starter branding

Canonical articles are standalone Markdown in [../docs/](../docs/README.md),
including actual headings, code and output. The website mounts Learn, Reference
and extension trees at their existing URLs with [layouts/](layouts/documentation.gsx).
Typed frontmatter supplies title/description metadata; the Markdown body is the
static children slot. Source navigation exposes those actual Markdown/layout
snapshots. Optional comment annotations generate checked Code/Preview/Output
views from the fenced source. Read the [contributor authoring guide](../docs/contributing/documentation.md).
Run `make docs-sync` after changing source-linked example files; normal builds
reject stale regions without writing them. Markdown-owned inline previews are
generated under `build/doc-examples/previews`. Full sample projects remain under
`examples/apps`. This does not imply general MDX or SSG.

The supplied website/public/logo.png is served unchanged from /logo.png and used in navigation, the hero and favicon. Design/spec Markdown moved to docs/design; executable examples remain under docs/.

Landing feature cards use source-backed code, a Solid2-to-GSX character morph,
and an illustrative async dependency sequence. The latter performs no network
work; the separately displayed boundary/capability examples show the supported
request path. The memory and agent-care drawings load lazily and honor reduced
motion. Selected Graphics Experiments assets retain the separate rights in
`public/graphics/NOTICE`. The focused `tests/hero_slideshow.mjs` checks the cards,
source copying, responsive/reduced-motion behavior and the unchanged live Counter.

The landing logo overlaps the navbar at its initial large size; on scroll the sticky navbar reveals its compact logo. Ordinary CSS owns the transition, using a generic browser scroll measurement from site-chrome.js. Other pages use the compact navbar logo immediately.

The documentation uses native Learn/Reference navigation and grouped GSX sidebars, with Markdown pages through the shared docs template. The native Goose document helper builds the right-side outline from the rendered headings (including safe unique IDs); the generic site presentation host measures scrolling to update aria-current. No Solid scroll-tracking code is used. Missing-feature docs are discussion backlog work, not published speculative guides; see docs/design/documentation-coverage.md.

## Completed features and project examples

`/features` presents curated capabilities in seven categories with short native
accordion details. The pending roadmap is separate at `/roadmap`; completed-work
records remain in the canonical repository backlog for project history. See the
[publication contract](../docs/design/public-status.md).

`/samples/todo` shows six exact project files from
[the ToDo application](../examples/apps/todo/README.md), with its running preview
at `/apps/todo/`. The app owns state and browser-persistence serialization in
Goose/Wasm. Its manifest links built artifacts to source hashes; 19 browser
checks cover the selected browser-only application scope. Backend persistence
and general forms/store support remain separate work.

The Learn guide `/learn/concepts/stores` and Reference `/reference/update`
cover the bounded record draft slice. `/learn/building/todo` introduces the actual
application project. The draft source is a compile-checked registry entry,
shared directly with the explorer. The canonical discovered route manifest records the current page inventory.

`make dist` packages this native site into `build/dist`; see
[the distribution contract](../docs/design/distribution.md) for relocation and
system-library requirements. It is a runtime bundle, not a compiler/toolchain
installer. `scripts/gandr doctor` reports the repository toolchain prerequisites.

## Application root and Source paths

This directory is the website application root. `app.json` selects `routes/`
and `components.gsx` for the `filesystem-site` build profile. Run `python3 build.py`
here to build the pages; from the repository root use `make build` / `make run`
to publish and serve the full native application. The app build currently relies
on this repository's toolchain; it is not a standalone installer.

Source headings are relative to this directory (`routes/...`, `site.css`),
while their code bytes remain the exact build-captured authored files. Teaching
examples live under Learn at `/learn/examples`; old `/examples` links remain
compatible. Multi-file players share Goose-controlled tabs and List/Tree views.
The Docs host preserves the actual left sidebar across compatible navigation;
this is separate from the planned public typed-router/URL-signal API.

The curated Features page uses dense categories and native expandable rows;
technical completed-work records remain in the canonical repository backlog.

Benchmark execution and reference adapters are maintained in the separate local js-framework-benchmark fork. This website consumes immutable result records with its own data validator; it does not import or launch the runner.

Learn is mounted at `/learn`; Reference is mounted at `/reference`, matching the
navbar labels. Markdown authoring remains in `docs/learn` and `docs/reference`.
The former `/docs` and `/docs/reference` URLs resolve through website aliases.

During watch, changed paths select the affected doit tasks; unchanged generated
bytes stop propagation. Page prose reuses the route plan and include selection
unless its explicit example references change. Export updates dirty copies;
periodic safety checks repair missing/replaced outputs. Startup and normal
builds retain full validation. See `docs/design/website-watch.md`.

Example displays have generator-declared per-example nodes in the contributor
`build/site-examples/tasks.json`. Dirty subsets use one invocation; shared
navigation/assembly stay separate. Preview/source connections come from the
catalog. The remaining provider edges and shared Source-index host-rebuild cost
are documented in `docs/design/website-watch.md`.

Source-view snapshots now live in generated JSON/revision data loaded by stable
native code. Editing an example no longer recompiles the host solely to update
its displayed source. Checksums, request-coherent snapshots and bundle resources
remain checked; this is independent of static export.
