# Filesystem routing

Implemented December 7, 2026. The reference is [SolidStart v2 FileRoutes](https://docs.solidjs.com/solid-start/v2/reference/routing/file-routes) and Solid's [nested filesystem conventions](https://docs.solidjs.com/reference/filesystem-routing/conventions/). File routing belongs to the application framework, rather than Solid's reactive core. This implementation adopts a subset, not API compatibility.

December 10 extension: [static Markdown templates](markdown-content.md) and named
indexes work. B200 adds matched reactive GSX layouts using required Children slots;
async route configuration, persistent navigation lifetimes and content collections remain open.

## Authoring

```text
website/
  components.gsx                 Shared component definitions
  routes/
    index.gsx                    /
    docs/
      index.gsx                  /docs
      routing.gsx                /docs/routing
    (guides)/
      examples.gsx               /examples
```

Every `.gsx` route defines `fn Page()`. Definitions from `website/components.gsx` are included in each page compilation. Reusing navigation/footer components is ordinary static GSX composition; these are not persistent route layouts. Add a page and rebuild: no server `if` statement or central page list is needed.

Document metadata is declared with static `Title` and `Meta` components inside GSX, including shared components. The compiler collects their output into the document head; a page without a `Title` gets a URL-derived fallback. The earlier `.meta.json` sidecars were removed and now produce a migration diagnostic. See [document-head.md](document-head.md) for the supported subset and reactive/lifecycle gaps. Routing behavior such as preloads remains separate future configuration work.

Rules:

- `index.gsx` and a parenthesized page stem such as `(home).gsx` remove the final segment; directories create nested paths. Markdown named indexes work under a matching template.
- Parenthesized directory groups contribute no URL segment.
- URLs are case-sensitive. Static names use ASCII letters, digits, hyphens, underscores and dots; leading underscores are reserved. Hidden entries and non-GSX/non-Markdown files are ignored. Markdown requires a matched static template.
- Colliding URLs fail the build, including collisions introduced by groups or `docs.gsx` plus `docs/index.gsx`.
- Dynamic `[id]`, optional `[[id]]`, catch-all `[...path]` and reserved `_layout` names fail explicitly. A same-name GSX file/directory pair creates a layout branch. One-parameter Children layouts wrap GSX or Markdown descendants; two-parameter metadata templates require a Markdown leaf.
- Limits: 1024 pages in the first-slice route planner and directory depth 32. The 1024 bound applies to discovery/plan generation; it does not claim that 1024 pages have been compiled, linked or browser-qualified. Build-source directories are trusted project inputs; this is not a runtime file server.

## Build and runtime

[packages/compiler/routes.goose](../../packages/compiler/routes.goose), launched by [scripts/gsroutes](../../scripts/gsroutes), discovers files, validates conventions and reads compiled page metadata, creates a deterministic plan and generates native dispatch. URL-derived module names stay stable when unrelated pages are added. All compiler and routing generation logic is Goose.

[scripts/build-site.py](../../scripts/build-site.py) orchestrates compilation. It calls the Goose GSX compiler with `--root Page --include website/components.gsx`, builds Wasm for pages with events/effects and packages generated models into one native route module. Python remains build orchestration. The server imports that generated module once.

Generated outputs are under `build/site_routes/`: `plan.json`, `manifest.json`, `routes.goose`, page model/client/manifest subdirectories and verified build caches. Browser modules live under `build/public/pages/` and are served only through generated `/_pages/MODULE.wasm` entries. Removed routes/assets remain unreachable even if old build files are still on disk. Source inspectors, CSS, transport capabilities and the earlier runtime demos remain explicit server routes.

Interactive pages emit their own native state image and Wasm URL. Static pages emit neither a state image nor a Wasm script. Navigation uses ordinary links, complete page loads and browser history. Module filenames identify routes, not immutable content hashes; immutable asset caching/versioned deploy manifests are not implemented.

Page cache keys include the compiled Goose compiler binary, pinned Wasm src/compiler/web stdlib, compiler options, shared source and page source/path. Output hashes are verified before reuse. A page edit rebuilds that page; a shared-file edit conservatively rebuilds all pages; metadata edits are GSX edits and rebuild that page. The build still scans the route tree and checks hashes. This is page-build reuse, not upstream Goose object-file incremental compilation or fine-grained shared-component dependency analysis. The native server link/build remains a separate step.

The normalizer in [packages/routing/routing.goose](../../packages/routing/routing.goose) ignores query strings for matching, accepts one trailing slash and decodes unreserved ASCII path bytes. It rejects malformed escapes, encoded separators/control bytes, duplicate slashes and dot/traversal segments. Requests select only build-generated routes/assets; URL strings never become filesystem read paths. Unknown or invalid routes fall through to the existing HTTP 404 response.

```bash
python3 scripts/build-reactor.py
make run

# Build only pages; this does not relink/restart the native server.
python3 scripts/build-site.py

# Isolated page-build fixtures may override these paths.
python3 scripts/build-site.py --routes website/routes --shared website/components.gsx \
  --out build/site_routes --public build/public/pages
```

## Wasm guidance and evidence

Leptos's [SSR/client agreement](https://book.leptos.dev/ssr/24_hydration_bugs.html) and [binary-size guidance](https://book.leptos.dev/deployment/binary_size.html) inform verification: keep one page's generated rendering/state/client aligned, reuse the generic host, and measure delivery rather than assuming Wasm is small. We retain Goose's existing binary-state ABI and bridge; no Rust ABI or JavaScript lazy-module mechanism is being copied.

[23 route checks](../../results/route-checks.json) cover nested/group discovery, collisions, metadata, explicit unsupported patterns, native dispatch, state/asset selection, normalizer rejection, add/edit/remove operations and verified build reuse/corruption recovery. [29 site checks](../../results/site-checks.json) exercise real HTTP and Chromium/Firefox navigation, browser history, static docs without Wasm, the interactive landing page, source preservation and layouts. [11 compiler CLI checks](../../results/goose-compiler-checks.json) include shared-file composition, dependency fingerprints and included-file diagnostics.

Follow-ups remain B017/B018: typed route configuration/preloads, reactive head ownership, route parameters and query access, nested layout composition/lifetimes, client navigation/cleanup, async route data/boundaries, route errors/404 components, endpoint modules, asset deployment, watch/rebuild and hot reload. Island splitting and shared Wasm libraries remain separately deferred.

## Requested content and rendering extensions, December 10

Static Markdown pages through GSX templates and selected application imports are implemented. The external `filesystem-site` profile also supports matched GSX/Markdown layouts and offline HTML export. The documentation website still renders noninteractive pages through the reactor; its compilation cache is separate from export. [Requirements](content-and-rendering.md) retain the broader planned per-route SSR/SSG policy and deployment adapters.

### Implemented folder-layout convention

Toby's latest preference is Solid's routing conventions, consulting TanStack for stronger alternatives and then Leptos; use Svelte-specific conventions only for a concrete gap. The layout convention pairs a file with a directory: `docs.gsx` wraps pages in `docs/`, including Markdown and GSX. This supersedes the earlier `+layout.gsx` choice. Nested layouts compose outer-to-inner; a named index supplies the branch landing content. Root-shell/pathless-layout declarations remain open.

Preserve descriptive pages and selected Solid-style named indexes such as `blog/(blog).gsx` → `/blog` and `docs/(documentation).md` → `/docs`. Existing `index.gsx` support remains. Named indexes, static metadata templates and ordinary GSX layouts are implemented. Discovery distinguishes a layout branch plus its index child from duplicate leaf routes. See [GSX route layout contract](route-layouts.md). See [design and source inspection](content-and-rendering.md#folder-layouts--b017b098) for B011 content slots, B017/B098 implementation and manifest-driven Source views of Markdown, layouts and referenced components (B096).

## CSS source provenance

Source views include exact CSS snapshots from the site root (parent of the
route directory), route root and each physical ancestor directory of the page.
Pathless groups retain their CSS ancestry. Files within a directory are sorted,
hidden CSS is ignored and unrelated sibling styles are excluded. Markdown and
GSX layout provenance comes first, followed by the ordered stylesheet list in
the route manifest. This is source discovery, not automatic style application,
scoping or CSS-import resolution.

A page or layout supplied to the router by absolute path appears only once in
Source, even if its compiler dependency is displayed relative to the site.

The Goose router generator interns each source file once across routes. CSS
only edits/additions/removals regenerate source snapshots without recompiling
unchanged page Wasm. Build discovery/input checks include these stylesheets.
The site shell serves its global CSS from the same captured snapshot shown by
Source, so a runtime file edit cannot silently disagree with the built page.
Rebuild to publish CSS changes. Legacy index/docs Source links use the same
route snapshots; shared-source views also include CSS from their ancestors.
CSS source is escaped and shown verbatim; no CSS syntax-coloring claim is made.
Focused coverage: tests/css_sources.py. Historical results remain immutable;
current site build reports are written under build/site_routes.

Focused CSS Source verification: `npm test -- --css-sources-only` (14 source,
cache and private compiler checks). `tests/nested_loading_browser.mjs` includes
Chromium/Firefox exact landing, Markdown/layout, legacy/shared Source and
served-CSS checks. The suites use generated allowlists for file access.

## Website application root and documentation navigation (B186/B191)

`website/` is the authored application root. Its `app.json` selects the
`filesystem-site` profile, `routes/` and `components.gsx`; `website/build.py`
delegates page compilation to the repository tooling through `--project`.
Existing explicit `--routes`/`--shared` test overrides remain supported. This
is not a standalone project installer or a new deployment adapter.

Source headings are application-relative: `routes/...`, `components.gsx` and
`site.css`. Manifests retain repository paths for provenance, and shown bytes
remain the captured authored files. Teaching routes live under
`routes/docs/examples/`; `/examples` and old per-example/Source paths remain
compatible aliases. Complete applications remain under `/samples`.

The website's presentation host replaces compatible native-rendered Docs shells
while moving the existing left sidebar into the new shell. It resumes matching
page Wasm, updates metadata/Source/outline, disposes the old owner and preserves
sidebar scroll and Back/Forward. Incompatible/non-Docs links use document
navigation. This does not implement a public client router, typed path/search
state, URL-bound signals or general nested application layouts (B017).
