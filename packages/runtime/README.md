# Runtime package

Reusable Goose runtime modules live here: owned tasks, streams, output regions,
and bounded collection support. Native and Wasm profiles share these modules
and retain their existing namespaces, ABI and generated `build/` paths.

This is a source boundary, not a new package manager or plugin system.
