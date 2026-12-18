---
title: "File routing / Gandr"
description: "Lay out a Gandr application with descriptive route files, named indexes and nested GSX layouts."
eyebrow: "LEARN / BUILDING APPS"
---

# Files become pages.

Put pages in routes/ at the application root. The build discovers their URLs and generates the native route table.

## The application root

A consumer project selects its filesystem-site profile, route directory and shared GSX file through executable `build.goose`. The directory containing that file is the application root. This repository's documentation application lives in `website/`; Source shows paths relative to that directory, starting with `routes/` instead of the monorepo prefix.

```text
build.goose
components.gsx
app.css
routes/
  index.gsx
  about.gsx
  blog/
    (blog).gsx
    archive.gsx
  (content)/
    docs.gsx
    docs/
      routing.md
```

The installed [`gandr check`](../reference/compiler.md#build-and-check), [`gandr build`](../reference/compiler.md#build-and-check) and [`gandr export`](../reference/compiler.md#build-and-check) commands use this selection. The documentation website retains its contributor-only `app.json`/`build.py` orchestration; consumer projects do not need those files. Keep reusable components and helpers outside `routes/` so they are not discovered as pages. The [complete website sample](../../examples/apps/filesystem-site/README.md) shows the actual executable configuration and layout files.

## Descriptive filenames become URLs

- `routes/index.gsx` becomes `/`.
- `routes/about.gsx` becomes `/about`.
- `routes/blog/archive.gsx` becomes `/blog/archive`.
- `routes/blog/index.gsx` becomes `/blog`.
- `routes/blog/(blog).gsx` also becomes `/blog`. Choose either index form, not both.

Every ordinary GSX page declares `fn Page()`. Its filename provides the route; no manual page registration is needed.

<!-- gandr:example {"ref":"DocRouteSource"} -->
```gsx
fn Page() {
    return (
        <main>
            <h1>Hello from a route.</h1>
        </main>
    );
}
```
<!-- /gandr:example -->

Shared definitions are supplied through the configured `components.gsx`. A folder named `lib/` does not automatically import its contents; shared definitions must be supplied through the supported build inputs.

## Parentheses have two distinct meanings

A parenthesized **filename** is a named index. `blog/(blog).gsx` serves `/blog`, and `(home).gsx` at the route root serves `/`. The name inside the parentheses is a descriptive source label, not a URL segment. Markdown can use named indexes too when it has a matching static layout.

A parenthesized **directory** is a pathless group. `(marketing)/about.gsx` serves `/about`; `(marketing)` organizes files but does not appear in the URL. Groups can contain nested directories and static Markdown layout chains.

Two files must not resolve to the same URL. For example, `about.gsx` and `(marketing)/about.gsx` collide, as do `blog/index.gsx` and `blog/(blog).gsx`. The build reports the collision rather than selecting one.

## A sibling file supplies a layout

Use a matching file/directory pair such as `docs.gsx` and `docs/`. The file wraps descendants of that directory; it is not a second `/learn` page. Ordinary GSX layouts declare `fn Layout(children: Children)` and place `{children}` exactly once. They may have their own signals and handlers. A child such as `docs/(docs).md` can supply the branch's landing page.

```text
routes/
  docs.gsx
  docs/
    (docs).md          /learn
    routing.md         /learn/routing
    reference.gsx
    reference/
      signals.md      /reference/signals
```

The `signals.md` page receives both layouts, outer to inner: `docs.gsx`, then `docs/reference.gsx`. Each layout places its `children` body exactly once and can require typed string frontmatter through its `page` parameter. Missing, duplicate, unknown or invalid required fields fail during the build. The Source link exposes the actual Markdown, each layout and associated CSS.

GSX leaves also receive matching one-parameter layouts, nested outer to inner. A typed Markdown template that requires `page` metadata rejects a GSX leaf because it has no frontmatter. Root-shell declarations, async route configuration, persistent layouts across navigation and automatic folder content catalogs are unsupported. Read [route layouts](building/layouts.md) for a running four-file example.

## Markdown pages and checked examples

Markdown supports headings with anchors, paragraphs, unordered lists, inline emphasis, links and fenced code. Raw HTML is displayed as text. Required frontmatter strings are checked; this is not a general YAML processor.

Source-backed example directives embed the same checked files used by the Code/Preview players. They do not create a second handwritten copy. Read [Markdown templates](../reference/markdown.md) for the supported authoring contract.

## Metadata, assets and page modules

Declare [`Title`](../reference/head.md#title) and [`Meta`](../reference/head.md#meta) in GSX; a static Markdown layout can feed them validated frontmatter. Later declarations override matching defaults. Reactive title updates and disposal restoration are outside this profile.

<!-- gandr:example {"ref":"DocRouteHeadSource"} -->
```gsx
<Title>File routing / Gandr</Title>
<Meta name = "description" content = "How page routing works." />
```
<!-- /gandr:example -->

Interactive pages receive their own Wasm module and state image. Static documentation delivers HTML and CSS without loading a page Wasm module. The current website still uses the native server; this is not an SSG export. The explicit native shell serves the website's public assets. Merely placing arbitrary files in `public/` does not establish a general application asset-serving API.

## The active route and query parameters

The native router matches the URL pathname; a query string does not select another page. `/learn/routing?topic=groups` therefore matches `/learn/routing`. A single trailing slash is accepted. Supported unreserved ASCII escapes are normalized; malformed paths, encoded separators, dot segments and duplicate slashes are rejected.

The documentation shell marks its active link and updates the right-hand outline. Compatible Learn/Reference links load the new native-rendered page while retaining the left sidebar, with Back/Forward support. This is a website navigation capability, not a public application router-state API.

There is no public typed route-binding or URL/query-signal API. The current site provides active-link presentation and compatible Docs navigation; native pathname matching ignores query strings. The [roadmap](../design/release-plan.md) records routing work outside this contract.

## Link intent on this documentation site

Hovering or focusing an internal link for 75ms warms its known page Wasm before
you click. Moving away sooner cancels the pending intent. The site preloads code
bytes without requesting the destination HTML, running components or fetching
application data. Compatible Docs navigation reuses the warmed bytes, including
an asset fetch still in progress.

The host limits speculative requests and retained bytes. Failed, expired or
oversized prefetches leave ordinary navigation available. This is a documentation
host capability; it is not a public typed Link or route-data API. Its small Goose
configuration lives in the website application's `config.goose`.

## Build and inspect a route

For a consumer project, run [`gandr build PROJECT`](../reference/compiler.md#build-and-check) for native rendering or [`gandr export PROJECT`](../reference/compiler.md#build-and-check) for a static directory with matched browser assets. See [the developer workflow](building/development.md).

From this repository's root, contributors can build the complete documentation server and run it:

```sh
make build
make run
```

To build only the documentation website's discovered pages, contributors can run its entry from the website directory:

```sh
python3 build.py
```

The page-only build updates generated files; publishing a changed native route table still requires relinking and restarting the server. Builds verify source/output hashes and reuse unchanged page outputs. Editing Markdown rebuilds that page; editing a layout invalidates its dependent pages. Generated files belong in `build/`, outside the authored `routes/` tree.

## Conventions that are not implemented

Dynamic `[id]`, optional `[[id]]` and catch-all `[...path]` routes are not supported. Neither are Svelte-style `+page`/`+layout` files, general API-route modules, dynamic-parameter SSG, general typed URL bindings or general persistent application layouts. Unsupported route patterns receive diagnostics; do not use them as static filenames.

Read the compact [route-file reference](../reference/routing.md), [project structure](project-structure.md) and [release roadmap](../design/release-plan.md) for the current scope.

## Static and server routes

Select static URLs in the executable Goose build configuration. Other routes
remain server rendered; selection follows final URLs rather than filenames or
pathless groups. Read [rendering modes](building/rendering.md#choose-static-routes)
for the actual configuration, export directory and mixed-host manifest.
