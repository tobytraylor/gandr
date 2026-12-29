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

This bounded slice supports `HTMLElement.focus()` and
`HTMLElement.blur()` in static default GSX event handlers. Blur uses the pinned
WebIDL operation, checked scope and existing deferred focusout path. A blur
handler may begin with one blur followed by scalar `i64`/`bool` writes, with the same failure and
reentry ordering as focus/write handlers; another ref operation is rejected.
Static components may receive a readonly alias of a parent-owned ref through a
direct `HTMLElement` prop and forward it through static children. Refs in resumable
state, keyed rows, async owners,
SVG elements, arbitrary method calls, and ref callbacks remain unsupported.

The installed SDK path is verified through an external filesystem app's normal
check/build/static export and native HTTP server. Generated binding source is
a build/distribution asset; checkout regeneration lives below build, and the
installed bundle supplies its matched immutable closure. Ref-enabled routes
hash the closure in the Wasm cache key. Native hosts serve the fixed binding
assets beside /_pages Wasm, and export includes them for interactive pages.
Removal of the last ref route retires those generated JS assets. No-ref clients
do not import them. Source-backed docs: [DOM refs](../reference/refs.md).

## Focus reentry boundary

When a browser `focusin` or `focusout` is synchronously raised during a
generated `HTMLElement.focus()` binding call, the bridge defers that occurrence
until the outer Wasm export has returned. Deferred focus events use a bounded
FIFO of 64 occurrences, preserve order without coalescing, and recheck the
node, event attribute, owner/component generations and live root before
dispatch. Disposal, root removal, stale attributes and queue overflow discard
work; `metrics.deferredFocusEvents` and `metrics.droppedFocusEvents` expose the
bounded accounting. Ordinary focus events outside a binding call remain
immediate. The bounded mixed-handler extension is specified below; typed focus payloads
and a new binding ABI remain excluded. The source-backed proof is
`examples/reactivity/RefFocusReentry.gsx` with native/Wasm and Chromium/Firefox
checks.

The two-ref teaching source also has an ordinary source-backed site preview at
`/demos/ref-focus-reentry`, linked from its Learn example. It uses the same
generic bridge and generated binding assets as other static ref routes.

## Qualified mixed focus/write boundary

A bounded default-synchronous extension is qualified: one `focus()` or `blur()`
operation must be the first event operation, followed only by scalar `i64` or
`bool` signal assignments. The browser export owns the focus preflight;
native `model::stage`/`apply` remains a focus-inert scalar projection and does
not claim DOM failure semantics. Text, record, collection, callback, `flush`,
`latest`, async-view, keyed and multiple-focus handlers remain rejected. The
generated client calls the checked ref operation before `model::stage`, so failure
leaves writes untouched; deferred focus events remain queued by the existing
bridge until the outer export returns. Native/O2 and Chromium/Firefox proof
covers success, failure, queued writes and disposal in
`tests/ref_focus_writes.py` and `tests/ref_focus_writes.mjs`.

The actions profile now rejects ref attachments with a source-located diagnostic: its generated client does not activate ref slots. No actions ref support is implied. The [source-backed mixed focus example](/learn/examples/ref-focus-writes) has a live static preview. The Awesome Goose and Goose Index reviews found no compatible GSX ref-ordering adapter; this slice reuses Gandr's existing binding preflight, model queue and focus-event FIFO without a new runtime ABI.

December26 found and repaired the resumable SDK asset handoff: generated
binding modules alone were insufficient because the native app host serves its
fixed binding JS names from the app output root. The builder now fingerprints
the matched closure, stages/repairs both compile and served assets, and retires
served JS after last-ref removal. `tests/resumable_ref_assets.py` checks exact
bytes, cached repair without needless native/Wasm rebuild and removal in both
source and packaged SDK paths. Real HTTP delivery with SDK
`0.1.0-dev.dba15ad08a16` passes Chromium/Firefox SSR resume and focus/blur checks
with exact matched asset bytes; see
`build/dec26-three-hour/sdk-live-ref-fixed.json`. The host allowlist and
binding ABI are unchanged.

Mechanical keyed-row and branch DOM mutations use the same bounded focus-event
deferral as generated ref calls. Focus restoration during a move cannot dispatch
a generated handler inside the publishing Wasm import. Deferred events retain
node identity, containment and generation checks and are discarded on disposal.
