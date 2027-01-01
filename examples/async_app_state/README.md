# Shared application state views

This is a bounded application-owner example, not a URL router. One generated
async-view Wasm module owns the root `shared` signal and switches between two
conditional views. Each view receives a typed callback prop that can update the
root signal and owns a local signal that resets when the view is remounted.
`RemoteSummary` requires two typed values from its rendered ancestor using
`from`. One value carries the result of the root async read through RouteA.
During refresh both the root and the nested summary keep showing the previous
result. They update together when the new result is ready.

The focused test proves native and optimized-Wasm ownership behavior, SSR frame
resume without a refetch, one browser module/instance across view switches,
stale generation rejection, request isolation, and disposal.

Dynamic linking, URL/history navigation, cross-request state, async query
sharing and default route packaging remain outside this example.

Kind: **specialized source bundle**, requiring the Gandr checkout and pinned
native/Wasm toolchains. From the repository root, run:

```sh
npm test -- --shared-app-state-only
```

This compiles the actual imported sources, writes a completed native SSR frame,
and resumes that frame in Chromium. Outputs live in `build/shared-app-state`.
The `loaded` signal is a real initial async read, completed by the controlled
test adapter before SSR; it is not an HTTP navigation or shared query cache.

The same test runs a job-free synchronous variant that provides the inherited
value from a source signal. It also exercises static Children, effects and
cleanup. The private compiler entry is `--async-view` without functions, with
optional Goose support for effect helpers. The root callback uses `flush()`, which
publishes before continuing and rejects a caller whose child generation was
retired. Lifecycle hooks, boundaries beyond unkeyed Show, refs and general
navigation are outside this example.
