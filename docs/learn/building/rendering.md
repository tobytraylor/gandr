---
title: "Rendering and resumption / Gandr"
description: "Choose request rendering or static generation, resume browser state and serve static pages on Cloudflare."
eyebrow: "BUILDING APPS"
---

# Rendering and resumption

Render native HTML, then activate the matching Wasm state.

1. The native renderer sends the initial HTML. An interactive page also receives its serialized state and a matching Wasm module.
2. The browser validates the state image and resumes the page from it. The DOM can stay in place.
3. Once active, the browser handles events and publishes reactive updates through Wasm.

For a concrete trace, follow the
[compiler output example](compiler-output.md) from GSX through the native
renderer and browser module.

## Native HTML
Pages are compiled to ordinary Goose renderers. Interactive pages include a bounded validated state image and a page-specific Wasm module. Noninteractive documentation pages need neither an application Wasm module nor a signal runtime in the browser.

The native host reuses connections for sequential complete HTTP/1.1 responses,
with a fresh request identity and cleanup between requests. An idle reused
connection expires after10s. HTTP/1.0, explicit close, rejected requests and
streaming responses close their connection; concurrent pipelined handlers are
not supported. Cloud/static hosting controls its own connection lifecycle.

For a native single-root app or filesystem site with the built-in native host,
write `workers=2` through `workers=16` to the build selection in `build.goose`.
The workers listen on the same port, and each connection stays with its worker.
The default is one worker. Filesystem sites serve both live and prerendered
routes with workers. Each worker owns its gzip and deflate encoder for eligible
complete live responses. Static export keeps its existing behavior. Custom hosts,
watch mode, and apps using Gandr's DB or auth providers require one worker.

The built-in filesystem host serves each route's Wasm directly from its loaded
asset. Development verifies the content hash when reading the file and serves
those verified bytes. Static export writes the same browser code used by native
serving.

The built-in filesystem host reuses its document and serialized-state buffers
for live requests. It serves public assets directly from bytes loaded at
startup. The transport can still copy an unsent suffix when a socket cannot
take the whole response immediately.

## Resumption
The browser validates the schema and state layout before copying the completed image into linear memory. Working examples resume without an initial refetch or DOM rewrite. This transfers owned pointer-free state, not live native pointers or pending I/O continuations.

Once the browser bridge starts, native consumer hosts can queue up to 32 plain
static-button clicks while Wasm loads. After accepting the state image, they
replay the clicks in order with a commit between events. Retired targets are
discarded. Forms, input events, links and generation-scoped controls wait for
the active client.

## Async initial rendering
The current async-view native adapter waits nonblockingly for a complete coherent result before returning HTML. Explicit same-input refresh/retry can retain the prior coherent view; see the [refresh example](../../../examples/async/Refresh.gsx). This is completed-response SSR, not compiler-generated incremental streaming SSR.

## Streaming initial HTML

The generated streaming profile emits short static leaf elements such as a
literal heading in one packet. Dynamic values and Loading slots retain their
own output boundaries.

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
cd my-site
gandr export
```

The resulting `build/gandr/static/` directory inside the project contains URL-shaped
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

The build uses the rendered HTML bytes to write the page and its gzip sidecar,
plus a Brotli sidecar when the native encoder is available. The native host
validates all declared representations,
then serves cached bytes
without rendering or recompressing on each request. It negotiates identity/gzip/Brotli,
sets `Vary: Accept-Encoding` and a separate ETag for each representation, and
supports conditional GETs. Editing the page requires rebuilding and replacing
the running host; development mode continues rendering the current page.
Component-level memoization and compressed streaming fragments remain planned.

[`gandr export`](../../reference/compiler.md#build-and-check) places the selected static routes and assets under
`build/gandr/static/`. Its `hosting.json` records the native renderer identity and lists every route as `static` (with a
file and SHA-256) or `server`. A host can serve static files directly and forward
server routes to the native application. This is a host-neutral plan. The
website's Cloudflare deployment is described below; the installed SDK does not
yet generate deployment configuration for a complete Cloudflare application.

Use `["*"]` to prerender every discovered route. With no prerender selection,
normal builds keep all routes server rendered, and [`gandr export`](../../reference/compiler.md#build-and-check) retains its
existing whole-site export behavior. Successful rebuilds replace the generated
static tree so removed selections do not leave old pages behind.

You can inspect this choice before compiling pages with `gandr plan` from the
project root:

| `prerender` selection | [`gandr build`](../../reference/compiler.md#build-and-check) delivery | [`gandr export`](../../reference/compiler.md#build-and-check) output |
| --- | --- | --- |
| None | Every route renders on requests | Every supported route exports as static HTML |
| Selected URLs | Selected routes use built HTML; others render on requests | Selected HTML and assets, with remaining routes marked `server` |
| `*` | Every route uses built HTML | Every supported route exports as static HTML |

The plan reports `build_delivery`, `export_delivery`, the selected URLs and the
export/manifest locations. It executes your trusted `build.goose` selection but
does not compile pages or create an export. Route discovery during check/build
validates the selected URLs. Deployment tools must use the resulting
`hosting.json` route modes and `serverFallback` value: a mixed export still
requires a server for its remaining routes, while an all-static export does not.

The export also records a `files` inventory with byte counts and SHA-256 hashes
derived from the actual writes, including page Wasm, browser runtime modules,
CSS and public assets. This lets deployment checks catch a missing interactive
asset as well as a missing HTML page. It is generated metadata, not another
asset list to maintain by hand.

The first mixed profile supports synchronous GSX/Markdown routes, matched layouts
and page Wasm. Dynamic parameter enumeration, live server-function/RPC routes,
request-dependent data and incremental regeneration remain unsupported. Keep
personalized or request-specific content on server routes; prerendered HTML is
shared build output. The documentation website uses its own build-time export
and Cloudflare host composition rather than this consumer project's per-route
selection.

## Cloudflare hosting

[gandr.dev](https://gandr.dev) uses static site generation with a Goose/Wasm
backend. Its documentation, Source views, features, benchmark pages and browser
assets are generated before deployment. Cloudflare Workers Static Assets serves
matching files directly, without executing Gandr's backend. Browser Wasm still
activates interactive pages from their completed state.

This separates page delivery from backend interactions. Reading an article does
not start its component renderer on the server. A live server call, mutation or
streaming demonstration still executes backend code; its response is not frozen
into a static file. See Cloudflare's [Static Assets documentation](https://developers.cloudflare.com/workers/static-assets/)
for the asset-first routing model.

### Server Wasm interactions

The website's typed server calls, server actions, dashboard and initial HTML
streaming execute Goose compiled to server-side Wasm in a Worker. The host adapter
connects requests, timers, cancellation and response streams to the existing Goose
task and rendering code. No Container or native server runs in Cloudflare for
this site. The local native server is used to generate the initial static pages.

The two streaming demonstrations send their ready shell and placeholders first,
then send patches as their async results become ready. Their completed state
activates browser Wasm without an initial refetch. Live action diagnostics are
also request-served and uncached, so a saved result is not replaced by a build-time
snapshot.

### Current deployment scope

The website deployment is working and has been checked in Cloudflare's local
runtime and on the public HTTPS site, including Chromium and Firefox interactions.
It is a beta website integration, not yet a general deployment command in the
installed SDK.

For your own supported synchronous filesystem site, [`gandr export`](../../reference/compiler.md#build-and-check)
already produces ordinary HTML and assets suitable for a static host, including
Cloudflare Static Assets. Automatically packaging an application's server routes,
bindings and provider configuration is separate from that static export.

The native SQLite and email/password/session previews are Code-only on the public
site. Their native implementations remain available locally. Cloudflare storage
and authentication adapters are not enabled. The action-preferences demonstration
uses shared, ephemeral Worker memory, not durable or per-user storage.

Website contributors can follow [Cloudflare publication](../../contributing/development.md#cloudflare-publication)
for the current build and deployment process. Broader adapter work is tracked on
the [roadmap](https://gandr.dev/roadmap).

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
[`gandr build`](../../reference/compiler.md#build-and-check) for native serving, or [`gandr export`](../../reference/compiler.md#build-and-check) to include the same
public files in `build/gandr/static/`. The export's `hosting.json` adds asset
paths, Content-Type values, byte counts and SHA-256 hashes using format 2; an
export without public assets retains format 1. Selected static pages and server
routes keep their existing rendering policy.

This first slice accepts URL-safe ASCII path components, up to 128 files,
256 KiB per file and 4 MiB total. Symlinks, `index.html`, route collisions and
reserved framework paths are rejected. Known lowercase extensions select their
Content-Type; other files use `application/octet-stream`. The normal shared
`app.css` remains separate. Arbitrary runtime directory mounts, larger-asset
configuration and automatic consumer deployment adapters remain unsupported.


When the optional native Brotli encoder is available during prerender/export,
Gandr also writes `.br` sidecars and records their size/hash in hosting.json
(`precompressed:2`). A missing encoder leaves a valid identity/gzip export.
The canonical native host validates every declared representation at startup
and serves stored Brotli without a live encoder; static deployment hosts must
configure their own sidecar negotiation. Cached gzip/Brotli variants share the
existing16MiB encoded-payload budget. These are complete-page representations,
not a component cache or permission to concatenate compressed fragments.
