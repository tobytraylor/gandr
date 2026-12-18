---
title: "Rendering and resumption / Gandr"
description: "Render native HTML, then activate the matching Wasm state."
eyebrow: "BUILDING APPS"
---

# Rendering and resumption

Render native HTML, then activate the matching Wasm state.

## Native HTML
Pages are compiled to ordinary Goose renderers. Interactive pages include a bounded validated state image and a page-specific Wasm module. Noninteractive documentation pages need neither an application Wasm module nor a signal runtime in the browser.

## Resumption
The browser validates the schema and state layout before copying the completed image into linear memory. Working examples resume without an initial refetch or DOM rewrite. This transfers owned pointer-free state, not live native pointers or pending I/O continuations.

## Async initial rendering
The current async-view native adapter waits nonblockingly for a complete coherent result before returning HTML. Explicit same-input refresh/retry can retain the prior coherent view; see the [refresh example](../../../examples/async/Refresh.gsx). This is completed-response SSR, not compiler-generated incremental streaming SSR.

## Streaming initial HTML

The separate [output runtime](../../../packages/runtime/output/demo.goose) demonstrates
immediate handles, bounded child streams and late patches through handwritten
producers. The compiler also has a bounded initial-streaming profile with a
real native HTTP/browser preview: see [streaming initial HTML](streaming.md).
It emits ready HTML, slots and later patches from supported static GSX trees.
This profile is distinct from the completed-response async-view adapter above.
Pending I/O and native pointers are not copied into a browser state image.

## Static generation

The synchronous filesystem-site profile can render its routes during export:

```sh
gandr new my-site --template filesystem-site
gandr export my-site
```

The resulting `my-site/build/gandr/static/` directory contains URL-shaped
`index.html` files and their CSS, JavaScript and page Wasm assets. A normal static
host can serve it without running Gandr. Interactive counters still work; static
generation describes when HTML is rendered, not whether a page is interactive.
The [complete filesystem-site sample](../../../examples/apps/filesystem-site/README.md)
includes matched GSX layouts, typed Markdown and an interactive route.

## Choose static routes

Add a prerender list to the existing Goose `build.goose`. These are discovered
URLs, so a named index such as `blog/(blog).gsx` is selected with `/blog`.
The build rejects unknown or duplicate selections.

<!-- gandr:example {"ref":"DocRoutePrerender"} -->
```goose
import std;
import os;

fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    for path in ["/about", "/counter"] {
        format(selection, "prerender=", path, "\n");
    }
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
```
<!-- /gandr:example -->

With this configuration, [`gandr build`](../../reference/compiler.md#build-and-check) renders `/about` and `/counter` during the
build and publishes their HTML under `build/gandr/prerender/`. The native host
serves those bytes without running their component renderers on requests. Other
routes continue rendering on each request. The counter still activates its
matching Wasm and works interactively in the browser.

[`gandr export .`](../../reference/compiler.md#build-and-check) places the selected static routes and assets under
`build/gandr/static/`. Its `hosting.json` records the native renderer identity and lists every route as `static` (with a
file and SHA-256) or `server`. A host can serve static files directly and forward
server routes to the native application. This is a host-neutral plan; automatic
Cloudflare/Vercel configuration is not implemented.

Use `["*"]` to prerender every discovered route. With no prerender selection,
normal builds keep all routes server rendered, and [`gandr export`](../../reference/compiler.md#build-and-check) retains its
existing whole-site export behavior. Successful rebuilds replace the generated
static tree so removed selections do not leave old pages behind.

The first mixed profile supports synchronous GSX/Markdown routes, matched layouts
and page Wasm. Dynamic parameter enumeration, live server-function/RPC routes,
request-dependent data and incremental regeneration remain unsupported. Keep
personalized or request-specific content on server routes; prerendered HTML is
shared build output. The documentation website itself still uses the native
server and has not adopted this consumer project's per-route selection.

## Static file serving

Filesystem-site applications can add a top-level `public/` directory. For
example, `public/assets/icon.svg` is available at `/assets/icon.svg`. No extra
configuration is needed. The build captures the files and their hashes; the
native host loads those captured bytes and serves exact registered URLs.
Changing the authored file does not change a running build. Rebuild to capture
the new bytes, then restart the application.

<!-- gandr:example {"ref":"ExamplePublicAssetsPlayer"} -->

**`build.goose`**

```goose
import std;
import os;
fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
```

**`routes/index.gsx`**

```gsx
fn Page() {
    return
    <section>
        <h1>Public assets</h1>
        <p>
            <a href="/hello.txt">Open the text file</a>
        </p>
        <p>
            <a href="/assets/icon.svg">Open the SVG image</a>
        </p>
    </section>
    ;
}
```

**`public/hello.txt`**

```text
hello from public assets
```

**`public/assets/icon.svg`**

```xml
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><path d="M0 0h1v1H0z"/></svg>
```
<!-- /gandr:example -->

Start from the filesystem-site template and add the shown files. Run
[`gandr build .`](../../reference/compiler.md#build-and-check) for native serving, or [`gandr export .`](../../reference/compiler.md#build-and-check) to include the same
public files in `build/gandr/static/`. The export's `hosting.json` adds asset
paths, Content-Type values, byte counts and SHA-256 hashes using format 2; an
export without public assets retains format 1. Selected static pages and server
routes keep their existing rendering policy.

This first slice accepts URL-safe ASCII path components, up to 128 files,
256 KiB per file and 4 MiB total. Symlinks, `index.html`, route collisions and
reserved framework paths are rejected. Known lowercase extensions select their
Content-Type; other files use `application/octet-stream`. The normal shared
`app.css` remains separate. Arbitrary runtime directory mounts, larger-asset
configuration and deployment adapters remain unsupported.
