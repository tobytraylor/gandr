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
gandr check
gandr dev --watch
```

The starter contains `build.goose`, `components.gsx` and `routes/`.
[Router configuration](configuration.md) shows what each file supplies.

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

## Check the route in the browser

Open `/about` at the URL printed by the watcher. Change the heading in
`routes/about.gsx`, save, and check that the browser shows the new text. Open
the route directly once as well, so you check the URL independently of any
link that points to it. Before sharing the change, run
[`gandr check`](../../reference/compiler.md#build-and-check).

## Shared components and assets

Put shared definitions in the selected `components.gsx`, or use supported
[application imports](../building/modules.md). Keep helper files outside
`routes/`: a GSX file discovered there is treated as a page or matching layout.
Place supported static assets in the project's top-level `public/` directory.

Continue with [route definitions](route-definitions.md),
[nested layouts](../building/layouts.md) and [rendering modes](../building/rendering.md).
