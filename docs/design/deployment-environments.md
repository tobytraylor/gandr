# Deployment environments — requested direction

## Cloudflare website implementation — December19

B027 is in progress. The website deployment uses Workers Static Assets for
prerendered HTML, source views, browser Wasm, styles and downloads. Matching
assets bypass Worker execution. Backend routes use a precompiled server Wasm
module and the provider capability adapter in `extensions/adapters/cloudflare`.
There is no Container or native executable in the deployment.

The first beta composition reuses existing generated server-function, rich-result,
action, dashboard and server-boundary dispatchers, the canonical task runtime and
both generated streaming renderers. It has one warm Worker-local Wasm instance,
request IDs/owned frames, asynchronous in-process demo lookups, timers, cancellation,
no-store RPC, same-origin request checks and bounded streaming writes. Responses
leave placeholders and subsequently send the existing patch format. Streaming
responses explicitly use identity encoding/no-transform: workerd's automatic gzip
otherwise buffered the small shell until the patches completed, reproduced in
the HTTP test. Static asset compression remains provider-owned.

This is a bounded beta host: eight root requests and32 total request contexts;
generated RPC admission is four frames per dispatcher (eight for the dashboard). The Wasm limit is96MiB;
current startup memory is about72MiB. Exhausted admission returns503 rather than
an unbounded queue. A Wasm trap poisons the instance. Ordinary code is not moved
into JavaScript. Application globals, including the action demo's process-memory
preferences, remain ephemeral and are not durable/user-isolated storage.

The user selected Code-only publication for `/database-reads`, `/auth-app` and
`/auth-reads` until Cloudflare storage/hashing/session adapters are qualified.
The exporter disables their Preview controls and supplies explicit explanatory
pages; it does not capture personalized initial state or simulate successful
backend behavior. Their source remains available. No production auth claim.

Website contributor assembly is in `website/cloudflare`. The ordinary consumer
SSG/export implementation remains Goose-owned; this site's custom native host
is prerendered through its actual HTTP renderer. Exact static bytes, hashes,
source generation and unresolved dependencies are recorded in
`build/cloudflare/export-report.json`; any failed dependency blocks promotion.
Deployment builds use a pinned compatibility date supported by local workerd.
Full native SQLite/libsodium support, generic external fetch bindings,
the legacy malformed-orders HTTP diagnostic, first-class consumer adapter/build configuration and broader host qualification
remain B027/B100 work. No released SDK capability is implied by this website host.

Reuse review: Awesome Goose and Goose Index were rechecked for this host work.
The existing `goose-http` candidate is a native host API; it does not supply a
Workers host for the generated task/stream/RPC ABI. Adapt the existing Gandr
dispatchers and generic Goose memory/runtime imports here. The native HTTP
library migration remains its separately deferred review.

The user explicitly authorized public hosting of the selected website graphics
on gandr.dev. Their existing separate copyright notice remains in place; this
does not relicense the effects under Apache2.0 or publish the graphics workshop.

Recorded December 10, 2026. Toby wants environment-aware development/builds and
deployment support, taking guidance from Solid/Vite. Initial target families:
**Cloudflare Workers**, **server-side WebAssembly**, and **native executables**.
Browser Wasm remains the client target for each full-stack profile.

This selects the direction and target families, not a completed deployment
adapter, new language syntax or a guarantee that all three qualify for the first
developer-preview release. B027 owns this work, coordinated with B082/B085 and
the public R21 gate. Actual Vite integration versus Goose-native orchestration,
specific portable Wasm ABI/runtime and release sequencing remain open.

## Reference architecture

[SolidStart v2](https://github.com/solidjs/solid-start/discussions/2281) describes
direct use of Vite's Environment API for client/server builds and deployment
plugins. [Vite environments](https://vite.dev/guide/api-environment) separate
runtime-specific resolution, execution and build configuration; they are more
than development/production environment variables. The
[Cloudflare plugin](https://developers.cloudflare.com/workers/vite-plugin/)
uses this API and runs development code in local `workerd`.

For Gandr, separate **code targets** (browser, server) from **deployment profiles**
(host, ABI, capabilities, configuration and packaging). Reuse one application
model and generated server-function interfaces; adapt host capabilities rather
than asking application authors to rewrite ordinary logic per provider. An
optional Vite integration could orchestrate compilation/assets/host development
without moving application semantics out of Goose or emitting JS application
logic. Do not assume existing JavaScript deployment plugins can accept our
Wasm/native artifacts unchanged.

## Initial profile families

| Family | Proposed artifact and host boundary | Work still required |
| --- | --- | --- |
| Cloudflare Workers | Server Wasm plus a small Worker host adapter and browser assets | Map Worker request/response, fetch, timers, bindings and streamed output to the shared task/server model; pin compatibility settings and test in `workerd` and the intended hosted environment. |
| Server-side Wasm | A Wasm module/component with an explicitly selected ABI and supported runtime | Choose a baseline host, WASI version/interfaces or explicit imports, HTTP entry model, async integration and capability policy. Establish portability with tests rather than calling every `.wasm` executable interchangeable. |
| Native | OS/architecture-specific executable and browser assets | Package the existing native reactor foundations, runtime/link dependencies, configuration, static assets and service lifecycle; establish the supported OS/architecture matrix. |

Cloudflare's [Wasm documentation](https://developers.cloudflare.com/workers/runtime-apis/webassembly/)
currently specifies precompiled modules for `WebAssembly.instantiate`, no Wasm
threading, and experimental partial WASI support. These are host constraints to
verify against when implementing the profile. Native libuv sockets, filesystem
assumptions and blocking-work pools cannot simply be carried into Workers. A
single-threaded host can still overlap asynchronous I/O through its host APIs.
Current browser modules import browser-specific capabilities; a server-side
Wasm profile is a separate integration, not running those artifacts unchanged.

## Common contract to specify

- One canonical deployment-profile configuration. Each environment has its own
  imports/exports, compilation options, assets, manifest and cache identity.
  Changes in host adapter, target, compiler or compatibility settings invalidate
  the appropriate outputs; server-only code/secrets stay out of browser bundles.
- A shared request/response and host-capability boundary for inbound requests,
  outbound I/O, clocks/timers, cancellation, streaming/backpressure, environment
  values and optional storage. Native owns listening sockets; a managed host
  normally supplies request callbacks. Preserve the shared task/ownership model.
- Early, source-level diagnostics when reachable application dependencies require
  capabilities unavailable in the chosen profile. Provider-specific facilities
  need explicit adapters/contracts, not silent polyfills or scattered platform
  branches in ordinary application code.
- Development and tests using the intended runtime where practical, with one
  browser build and the selected server profile coordinated together. Record
  host/version/capability differences rather than claiming perfect dev/prod
  equivalence.
- Versioned packaging for assets, SSR/resumption schemas and RPC endpoints;
  secrets/configuration, request isolation, memory/CPU/body limits, logging and
  lifecycle behavior documented per profile. Existing restricted prototype HTTP
  handling does not establish production readiness.

An initial implementation should exercise the same small app's native/server
render, browser resumption and typed server call under the selected first
profile, then use that contract to add the other profiles. Confirm streaming,
abort/disposal and concurrent-request isolation before claiming them supported.
Vercel is a reference/example from the discussion, not an initial promised
adapter; additional providers follow demonstrated runtime/ABI compatibility.

## Text-processing acceleration

The accepted [text-processing build policy](text-processing.md) defaults browser
Wasm to compact implementations without explicit SIMD, keeps used functionality
intact and excludes server-only/unused dependencies. Native servers may use
compatible acceleration; server Wasm requires a verified host contract. B245
measures size and speed before adding browser policy switches. These are queued
requirements.

## Related deferred playground

B094 remains deferred. A precompiled compiler running in a Worker is different
from executing newly generated Wasm during that request. Ordinary Workers'
documented precompiled-module restriction means the latter requires a separately
verified facility/service or execution in the user's browser. Revisit that
feasibility independently of normal application deployment; this direction does
not authorize implementing the playground or deploying infrastructure.

## Static and dynamic route delivery, December 10

B100 records per-route SSG alongside request SSR. Each deployment adapter must describe which generated HTML/assets the host serves directly, which routes invoke the server, and where RPC/API requests go. Static rendering and client Wasm interactivity are independent. The bounded `filesystem-site` profile already exports synchronous GSX/Markdown routes for a plain static host, including interactive page Wasm. General per-route policy and cloud adapters remain planned; see [B098–B100 requirements](content-and-rendering.md).


## Deployment adapters in the extension model — December17

Chosen term: deployment adapter. These are managed source packages like
other extensions and may be sourced locally or remotely. They participate in
the Goose-configured build through a documented core contract: select the server
target/host capabilities, generate provider entry/configuration and routing,
package static/prerendered assets, and reject unsupported application capabilities.
They are not a dynamic runtime plugin system or an assumption that browser Wasm,
server Wasm and native executables share one ABI. The current folder candidate is
extensions/adapters/cloudflare; exact package paths/API remain design work.

An extension can supply a runtime library, build integration, deployment adapter
or a combination. Reserve connector for service integrations where useful; avoid
a second package resolver or privileged first-party installation path. B027/B110
own the build/host contract; B320/B321 align organization/documentation. No adapter
has been implemented by this naming discussion.

Terminology checked December17: SvelteKit calls its deployment plugins adapters;
Nitro calls its target configurations deployment presets; TanStack Start documents
provider-specific Vite plugins and Nitro integration (its Cloudflare guide uses
@cloudflare/vite-plugin). References:
https://svelte.dev/docs/kit/adapters, https://nitro.build/deploy,
https://tanstack.com/start/latest/docs/framework/react/guide/hosting.

## Static rendering data on Cloudflare — December17 discussion

External to a Wasm binary does not necessarily mean fetched from a public URL.
Cloudflare distinguishes uploaded Worker modules from Static Assets:

- Wrangler normally bundles server JavaScript into an entry module, and supports
  additional deployed modules: `.html`/`.txt` as strings, `.bin` as ArrayBuffer
  and `.wasm` as a WebAssembly.Module. These are uploaded with the Worker and
  resolved by its module registry. Importing bundled rendering data does not
  require an application HTTP fetch or an application-managed asset cache.
- Static Assets live in a separate asset service. A Worker can asynchronously
  request them through `env.ASSETS.fetch(...)`. That is an actual asynchronous
  asset-access boundary, even though it is Cloudflare-hosted rather than a
  public Internet request. Account for availability, timing, version identity
  and cache policy if using that design.
- A supported Node-compatible Worker can also expose its read-only bundled
  modules through `/bundle` in a virtual filesystem. This does not establish
  Gandr/WASI filesystem support or make native file paths portable.

SolidStart2 uses Vite client/server environments and can use the Cloudflare Vite
plugin directly. Cloudflare's SolidStart deployment guide also describes an
output with `.output/server/index.mjs` as Worker entry and `.output/public` as
static assets. Exact paths/chunking depend on the chosen deployment plugin and
configuration; there is no blanket requirement that every server dependency,
client script and asset be one JavaScript file.

Vite code splitting is not exclusively a browser optimization. Client chunks
control browser downloads; server builds can also retain a module graph and
lazy imports. A Node host generally loads deployed modules from its filesystem;
a Worker resolves uploaded modules through its registry. A deployment bundler
may flatten those server chunks back into one entry, so actual lazy server
loading depends on adapter/bundling settings. It can defer server module
loading/evaluation; do not assume it automatically reduces cold-start or memory
costs on every host. See [Vite SSR builds](https://vite.dev/guide/ssr) and
[Wrangler additional modules](https://developers.cloudflare.com/workers/wrangler/bundling/#find-additional-modules).

For a future Gandr adapter, evaluate a deployment-packaged binary rendering-data
module before adding remote asset reads to SSR. Import/startup/memory/copy costs
and Worker size limits still matter. No external chunk format, asset-cache API
or Cloudflare adapter is implemented by the current static-literal coalescing
work; GSX authoring stays unchanged.

Sources: [SolidStart2 deployment plugins](https://v1.solidjs.com/solid-start/v2/guides/deployment-plugins),
[Cloudflare Solid guide](https://developers.cloudflare.com/workers/framework-guides/web-apps/more-web-frameworks/solid/),
[Worker bundling and module types](https://developers.cloudflare.com/workers/wrangler/bundling/),
[Static Assets binding](https://developers.cloudflare.com/workers/static-assets/binding/),
[read-only bundle VFS](https://developers.cloudflare.com/workers/runtime-apis/nodejs/fs/).

### Module locality and asset-cache latency clarification

Uploaded Worker modules are resolved through the deployment's runtime module
registry, not an application `fetch()` against the asset service. This does not
promise zero load latency or that every byte is already resident: isolate startup,
module loading/evaluation and transferring data into Wasm can still cost time.
Cloudflare's public module contract is not a guarantee of physical disk/memory
placement. An asynchronous dynamic import alone does not imply an HTTP request.

Static Assets includes images, CSS, browser JavaScript, HTML and other files,
and can serve browsers directly without running the Worker. A Worker can also
read those assets via its binding. Cloudflare caches assets across its network,
but its documented first request can fetch from storage; tiered caches help on
subsequent misses. Assets are therefore not guaranteed to be already cached next
to the executing Worker, and asset binding reads should remain modeled as
asynchronous I/O. [Caching behavior](https://developers.cloudflare.com/workers/static-assets/#caching-behavior).
