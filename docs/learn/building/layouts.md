---
title: "Route layouts / Gandr"
description: "Apply reactive GSX layouts through matching files and folders."
eyebrow: "BUILDING APPS"
---

# Route layouts

A matching sibling file wraps the pages inside its folder with an ordinary Children slot.

## Match files and folders

A file such as `blog.gsx` beside `blog/` defines the layout for that branch.
It is not another `/blog` page. Put `fn Layout(children: Children)` in the file
and `fn Page()` in each leaf. A named index supplies the branch's landing page.

```text
routes/
  blog.gsx
  blog/
    (blog).gsx             /blog
    details.gsx
    details/
      (details).gsx        /blog/details
```

The details page receives `blog.gsx`, then `blog/details.gsx`. Physical ancestry
determines the chain; unrelated pathless groups do not inherit a layout simply
because their pages share a URL prefix.

## Use the ordinary Children slot

The running example uses four actual website route files. Its outer layout
places the selected page with `{children}`; the details branch adds a second
layout. Each file can declare its own signal named `count` without sharing it.

<!-- gandr:example {"ref":"ExampleRouteLayoutsPlayer"} -->

**`route-layouts.gsx`**

```gsx
fn Layout(children: Children) {
    signal count = 0;
    return (
        <main>
            <Title>Layout default / Gandr</Title>
            <h1>Route layouts</h1>
            <p>Outer count: {count}</p>
            <button
                onClick={() => count++}
            >Increment outer layout</button>
            <nav>
                <a href="/demos/route-layouts">Index page</a>
                <a
                    href="/demos/route-layouts/details"
                >Nested page</a>
            </nav>
            {children}
        </main>
    );
}
```


**`route-layouts/(route-layouts).gsx`**

```gsx
fn Page() {
    signal count = 10;
    return <>
        <Title>Layout index / Gandr</Title>
        <h2>Index page</h2>
        <p>Page count: {count}</p>
        <button onClick={() => count++}>Increment page</button>
        <a
            href="/source/page/demos/route-layouts"
        >View route sources</a>
    </>;
}
```


**`route-layouts/details.gsx`**

```gsx
fn Layout(children: Children) {
    signal count = 100;
    return (
        <section>
            <h2>Nested layout</h2>
            <p>Nested count: {count}</p>
            <button
                onClick={() => count++}
            >Increment nested layout</button>
            {children}
        </section>
    );
}
```


**`route-layouts/details/(details).gsx`**

```gsx
fn Page() {
    signal count = 20;
    return <>
        <Title>Nested page / Gandr</Title>
        <h3>Nested page</h3>
        <p>Page count: {count}</p>
        <button onClick={() => count++}>Increment page</button>
        <a
            href="/source/page/demos/route-layouts/details"
        >View route sources</a>
    </>;
}
```
<!-- /gandr:example -->

Increment the page and each layout independently. Only the changed binding is
updated, and the other counters retain their values.
[Browse all four source files](../../../website/routes/demos/route-layouts.gsx) with the List/Tree
file picker directly above the code. The preview's View route sources link shows the actual
leaf, its matched layouts and associated CSS.

## Navigation and page modules

Each leaf is compiled with its own complete layout chain. Events in a layout
make that leaf interactive even if the leaf itself has no events. Interactive
leaves receive matching page-specific Wasm and resumable native state; an entirely
static chain needs no browser module.

Navigation in this example loads a new document and initializes a fresh chain.
Layouts are not retained across route navigation. Static [`Title`](../../reference/head.md#title) and [`Meta`](../../reference/head.md#meta)
declarations use the existing ordering: a later declaration in the leaf can
override a layout default.

## Markdown in the same hierarchy

A one-parameter GSX layout can also wrap a Markdown descendant. Typed Markdown
templates still use `Layout(children: Children, page: Metadata)` and validate
required string frontmatter. These templates can appear inside ordinary GSX
wrappers. A GSX leaf has no Markdown frontmatter, so applying a metadata-only
template to it fails with a contract diagnostic.

The current Markdown frontmatter block and field-validation rules still apply.
See [Markdown templates](../../reference/markdown.md).

## Build and inspect

The normal filesystem site build discovers layouts automatically; no per-page
layout list is required. Direct compiler use accepts repeated `--layout` inputs
in outer-to-inner order. Source snapshots and cache keys include the whole chain.
A leaf edit rebuilds that leaf; a layout edit rebuilds its descendants. Publishing
new native routes still requires relinking and restarting the server.

This slice uses the default GSX route compiler. Async route configuration,
dynamic parameters, persistent navigation lifetimes and a special root-shell
declaration are unsupported. Ordinary layouts have one required Children
parameter and reuse its exact-once placement and forwarding rules.
