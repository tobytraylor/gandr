# Shared application state views

This is a bounded application-owner example, not a URL router. One generated
async-view Wasm module owns the root `shared` signal and switches between two
conditional views. Each view receives a typed callback prop that can update the
root signal and owns a local signal that resets when the view is remounted.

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

The same test runs a job-free synchronous variant with only the `loaded`
declaration and its display removed. It retains the actual imported views,
callbacks and root state, and resumes through the same browser bridge. The
private compiler entry is `--async-view` without functions/support; automatic
flush is supported, while effects, lifecycle hooks, UI boundaries beyond
unkeyed Show, and refs are excluded. The root callback uses `flush()`; the owner publishes
before continuing and rejects a caller whose child generation was retired. This does
not select a new general-purpose app or navigation profile.
