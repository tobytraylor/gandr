# Compilation examples

`scripts/build-compilation-examples.py` builds the source-backed teaching
artifacts in `build/compilation/`. The input GSX files remain the canonical
examples under `examples/reactivity` and `examples/compilation`; the build output
contains exact source projections, compiler-emitted Goose, Wasm, native
execution evidence, and a hash manifest.

The generated `sync/project` and `async-static/project` directories are the
viewer-shaped trees: `src/App.gsx` is the canonical source projection and
`generated/` contains the exact Goose files emitted by `scripts/gsxc`. Rebuild
them with the normal pinned toolchain; the builder invokes flags equivalent to
`gsxc SOURCE --namespace NAME --out OUT` and, for the async example,
`gsxc examples/compilation/AsyncParentChild.gsx --async-view --functions
examples/compilation/Requests.gsx --support examples/async/signal-capabilities.goose
--namespace async_parent_child_model --out OUT`. No additional package or
configuration format is involved.

The examples deliberately show the current bounded contracts. They do not
claim arbitrary async hoisting, dynamic child ownership, or streaming SSR.

The matching `sequential.js` and `parallel.js` files are runnable equivalents
with an injected `fetchNumber`; the latter uses `Promise.all`. Run
`node tests/compilation_requests.mjs` to verify deferred dispatch order and
equal results.
