---
title: "Router setup / Gandr"
description: "Create a filesystem-routed application and select its routes in executable Goose configuration."
eyebrow: "ROUTING"
---

# Router setup

Start with the filesystem-site template:

```sh
gandr new my-site --template filesystem-site
cd my-site
gandr check .
gandr dev --watch .
```

The starter contains `build.goose`, `components.gsx` and `routes/`. Its executable
Goose configuration selects the filesystem-site profile, the route directory
and shared component definitions. Pages declare `fn Page()`; the build derives
their URLs from their paths. You do not register each page manually.

Read [code and filesystem configuration](configuration.md) for the distinction
between executable build selection and a planned manual route tree.

## Add a page

Create `routes/about.gsx` with this complete page:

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

It serves `/about`. A file named `routes/blog/archive.gsx` serves
`/blog/archive`. Adding or removing route files changes discovery on the next
watch build. Failed builds retain the last good served generation.

## Shared components and assets

Put shared definitions in the selected `components.gsx`, or use supported
[application imports](../building/modules.md). Keep helper files outside
`routes/`: a GSX file discovered there is treated as a page or matching layout.
Place supported static assets in the project's top-level `public/` directory.

An interactive page receives its own Wasm client. A page with no client
interaction can deliver HTML without a page Wasm module. Native SSR and
build-time HTML generation are separate choices; see
[rendering modes](../building/rendering.md).

## Configure the build

Read [application configuration](../building/configuration.md) for the real
`build.goose` selection fields, static routes, CSS and native host selection.
The installed commands do not require the Gandr website's Python build scripts.

Continue with [route definitions](route-definitions.md), then
[nested routes and layouts](../building/layouts.md).
