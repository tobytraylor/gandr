# Cloudflare host adapter — beta website profile

`runtime.js` supplies Worker request/response, bounded bodies, timers,
in-process asynchronous demo lookups, cancellation and streamed output over the
existing Goose ABI. Generated routing, validation, typed codecs, task graphs,
rendering and application behavior remain Goose. The pinned browser runtime's
memory/text/print adapters are reused without DOM dependencies.

The current website composition/build and explicit unsupported-capability policy
are under `website/cloudflare`. This adapter does not provide native libuv,
filesystem access, SQLite or libsodium. Optional read-only file imports must be
explicitly provided as a build-captured map; unavailable files fail the read.
Unknown imports fail at instantiation. A callback trap poisons the instance.

The module uses one persistent instance per Worker isolate, request IDs and
bounded generated frames. Never treat process-global values as user-specific or
durable storage. Async host calls resume only their still-live request context;
stream cancellation retires its work, and writes are bounded by stream credit.
The static asset service runs before the Worker, except configured backend paths.

## Ordinary filesystem-site static exports

An exported filesystem-site can use Cloudflare Static Assets without the
website-specific Worker composition. First run `gandr export`; the directory
`build/gandr/static` is the deployment artifact. It is eligible for a
static-only deployment only when `hosting.json` has `serverFallback: false` and
every route has `mode: "static"`. A mixed export, a server route, or a
request-dependent route still requires a native/Worker host and must not be
uploaded as a static-only site.

This adapter includes [static-assets.wrangler.jsonc](static-assets.wrangler.jsonc)
as a starting configuration. Copy it into the project, choose its application
name and adjust the asset
directory if the output is relocated. `html_handling` is
`auto-trailing-slash`, so a route such as `about/index.html` remains available
at `/about`; `not_found_handling` is `none` so the export cannot turn an
unknown route into an SPA index fallback. Use the accompanying
`.assetsignore` file at the root of the exported asset directory to exclude
`hosting.json`, which is build metadata rather than a public application file.

Before handing the directory to Wrangler, run the artifact-only check:

```sh
# Run from your application's root; these optional adapter tools currently
# come from a framework checkout rather than a generic SDK deployment command.
framework=/path/to/gandr
cp "$framework/extensions/adapters/cloudflare/static-assets.wrangler.jsonc" wrangler.jsonc
gandr export
cp "$framework/extensions/adapters/cloudflare/static-assets.assetsignore" build/gandr/static/.assetsignore
python3 "$framework/extensions/adapters/cloudflare/validate_static_export.py" build/gandr/static
# Use an explicitly installed project-local Wrangler; this does not upload.
npx --no-install wrangler deploy --config wrangler.jsonc --dry-run
```

The validator checks the route mode, server-fallback flag, complete generated
`files` inventory and matching route/representation/public-asset metadata,
including sizes/hashes for page Wasm, CSS and browser support modules. Older
exports without that inventory must be regenerated. It does not build, mutate,
install, or deploy anything. Python is optional deployment tooling using its
standard-library file/hash/CLI APIs, separate from the Goose-owned exporter.
The `.gz`/`.br` sidecars are native-host representations; this static Assets
configuration does not install a sidecar-negotiation Worker.
KV/R2, dynamic server routes,
authentication, and cache bindings are outside this static-only path.

Generic application build/config integration, external service bindings, storage,
auth and broader production qualification remain tracked under B027.
