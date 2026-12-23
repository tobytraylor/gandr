# Logical DOM refs

The first ref slice is a browser-only, static-profile capability. A component
declares a typed logical slot and attaches it to one intrinsic element:

```gsx
fn App() {
    ref button: HTMLElement;
    return <button ref={button} onClick={() => button.focus()}>Focus</button>;
}
```

The compiler emits a non-serialized logical slot marker. After activation the
browser bridge resolves that marker in the current page scope; `focus()` is a
checked operation. Activation rejects when the marker is absent. A stale,
incompatible, or throwing DOM operation publishes no reactive update and is
recorded by the bridge in `metrics.refFailures` (the generated client also
exposes its numeric `ref_diagnostic()` status). Server rendering performs no
ref operation.

This bounded slice supports only `HTMLElement`, `focus()`, static default GSX,
and event handlers. Refs in resumable state, props, keyed rows, async owners,
SVG elements, arbitrary method calls, and ref callbacks remain unsupported.

The installed SDK path is verified through an external filesystem app's normal
check/build/static export and native HTTP server. Generated binding source is
a build/distribution asset; checkout regeneration lives below build, and the
installed bundle supplies its matched immutable closure. Ref-enabled routes
hash the closure in the Wasm cache key. Native hosts serve the fixed binding
assets beside /_pages Wasm, and export includes them for interactive pages.
Removal of the last ref route retires those generated JS assets. No-ref clients
do not import them. Source-backed docs: [DOM refs](../reference/refs.md).
