---
title: "Route definitions / Gandr"
description: "Lay out a Gandr application with descriptive route files, named indexes and nested GSX layouts."
eyebrow: "LEARN / BUILDING APPS"
---

# Route definitions

Put pages in the route directory selected by `build.goose`. An ordinary GSX
page declares `fn Page()`. See the [complete first page](setup.md#add-a-page).

- `routes/index.gsx` serves `/`.
- `routes/about.gsx` serves `/about`.
- `routes/blog/archive.gsx` serves `/blog/archive`.
- `routes/blog/index.gsx` or `routes/blog/(blog).gsx` serves `/blog`.
- `routes/(marketing)/pricing.gsx` serves `/pricing`.

A parenthesized filename is a **named index**. A parenthesized directory is
a **pathless group**. Choose one index per directory. The build rejects any
two files that resolve to the same URL.

Put reusable components in the configured shared GSX file or import them
from outside the route tree. See [router configuration](configuration.md).

## Layouts and Markdown

A sibling file and directory define a layout chain. In this tree, the
Markdown page at `/docs/reference/signals` receives both layouts, outer to inner.

```text
routes/
  docs.gsx
  docs/
    (docs).md           /docs
    routing.md          /docs/routing
    reference.gsx
    reference/
      signals.md        /docs/reference/signals
```

A regular layout declares `fn Layout(children: Children)` and places
`{children}` once. A Markdown layout can also require typed string frontmatter.
A GSX leaf can use the one-parameter layout. See the
[runnable layout example](../building/layouts.md) and
[Markdown reference](../../reference/markdown.md) for checked frontmatter
and source-backed examples.

The documentation site's Source view shows the page and its associated
layouts and CSS. The example application includes the executable selection
and layout files. [Filesystem-site example](../../../examples/apps/filesystem-site/README.md)

## Page metadata

Use [`Title`](../../reference/head.md) and [`Meta`](../../reference/head.md)
to set static metadata.
Later declarations override matching defaults.

<!-- gandr:example {"ref":"DocRouteHeadSource"} -->
```gsx
<Title>File routing / Gandr</Title>
<Meta name = "description" content = "How page routing works." />
```
<!-- /gandr:example -->

## Build and inspect a route

Run [`gandr build`](../../reference/compiler.md) for native rendering or
[`gandr export`](../../reference/compiler.md) for static HTML and
its matched client assets. Interactive pages get a page-specific Wasm module.
Static documents can ship HTML and CSS alone. An edited layout invalidates
its dependent pages. Build output lives in `build/`.
[Rendering modes](../building/rendering.md)

## Conventions that are not implemented

Dynamic `[id]`, optional `[[id]]` and catch-all `[...path]` syntax receive
diagnostics. See [current routing scope](../routing.md#current-scope) for
the remaining application router work.
