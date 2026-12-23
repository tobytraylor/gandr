# DOM references proposal

Status: historical design alternatives. A bounded static typed-slot focus slice
is now implemented; see [logical DOM refs](logical-dom-refs.md) and the
[Reference](../reference/refs.md). The broader alternatives below remain proposals.

## Why this needs a separate decision

Solid 2 lists refs alongside context and composition, but a Gandr ref cannot be
treated as a JavaScript DOM object stored in component state. Native Goose SSR
has no browser object, and browser objects in the existing binding layer remain
JavaScript-owned `Handle { scope, id }` capabilities. Those handles are
scope-bound, non-serializable, invalidated by disposal, and rejected across
scopes. The browser binding layer is therefore a useful implementation base,
not the application-facing GSX API.

The existing bindings already provide the important lower-level behavior:
typed interface handles, scope membership checks, callback cleanup, borrowed
event expiry, schema validation and disposal. They deliberately do not add GSX
syntax or infer ownership from a DOM API name. A ref proposal should reuse that
layer instead of adding a second DOM-handle table. The current ecosystem review
also recommends generated Goose/browser bindings when the browser API is the
actual boundary; no suitable Goose community ref package has been established
as a replacement for this lower layer in the Awesome Goose or Goose Index
inventory.

## Option A — compiler-managed logical ref slots (recommended)

Illustrative syntax, not accepted syntax:

```gsx
fn SearchBox() {
    ref input;
    return <input ref={input} />;
}
```

The `ref` declaration and markup above are illustrative only; no `ref`
declaration or attachment is currently accepted by GSX. The example
deliberately does not show an `effect()` or lifecycle spelling: the current
effect contract requires a tracked expression and does not define a no-argument
browser lifecycle effect. A future operation after readiness must be selected
as part of this proposal rather than implied by the snippet.

The authored value is a logical ref slot owned by the component instance. The
compiler assigns the slot to the element during browser activation and clears
it when that element or component generation is disposed. A separate typed
operation would turn a ready logical slot into a browser-binding handle for a
specific selected interface, rather than exposing a raw integer or selector.

Properties of this option:

- On the server, the slot is absent/not-ready. SSR must never attempt `focus`,
  measurement or another browser operation, and the slot must not enter the
  serialized state image.
- On the browser, assignment happens after the corresponding element exists.
  Reads before assignment return a typed not-ready result instead of a null
  object that can be accidentally dereferenced.
- The slot carries the component/output generation. A stale event or delayed
  callback cannot use a ref after remount; disposal invalidates the associated
  browser handle and removes registered listeners according to the existing
  scope cleanup contract.
- A ref can be forwarded only through an explicitly typed component prop. It
  is not a general value that can be copied into a signal, async frame, server
  function argument or SSR state.

This fits Goose's current restrictions: no escaping function values are needed,
the compiler already owns GSX element identity, and the browser bridge already
has scoped typed handles and cleanup. It still requires a small typed ref-slot
ABI and diagnostics for invalid contexts.

## Option B — explicit callback ref

Illustrative syntax, not accepted syntax:

```gsx
fn SearchBox(node: DomRef) {
    return <input ref={(node) => on_ready(node)} />;
}
```

The renderer would call a user callback when the element mounts and call it
again with an invalidated value on disposal. This resembles callback-ref
patterns in JavaScript frameworks and can express custom setup, but it is a
poor first fit for Gandr. Goose v1 function values cannot escape, callback
capture and automatic dispatch are explicitly unsupported in the current
browser binding slice, and callback reentry/traps have a deliberately narrow
failure policy. Adding callback refs first would therefore require a new
closure/dispatcher ABI, callback lifetime rules, stale-generation checks and
SSR no-op behavior all at once.

Option B could become a later surface built on Option A's logical slot, but it
should not define the ownership model. A callback must receive a typed logical
ref or scoped binding handle, never an untracked physical DOM pointer.

## Proposed bounded contract

If Option A is accepted, the first implementation should be limited to:

1. one named ref slot attached to one intrinsic element in a static component;
2. a compiler-known interface kind selected from the generated browser binding
   definitions;
3. browser-only reads and calls from supported event/effect bodies after the
   slot is ready;
4. generation-checked disposal that invalidates the physical handle;
5. a native/SSR result that remains deterministic and contains no ref handle.

The compiler should reject refs in signals, async results/parameters, keyed
row state, serialized records, server functions, arbitrary helper calls,
dynamic component selectors and unsupported callback captures. It should also
reject two ref attachments to one slot and stale/ref writes that are not tied
to the owning component generation. These restrictions keep refs a browser
capability boundary rather than a second state or ownership system.

The initial browser behavior should expose a typed `ready`/`get` operation and
return the existing binding `Outcome<T>` for browser failures. It should not
silently return a physical handle on the server, issue `querySelector` from
user code, or serialize a handle for later resumption. Cleanup must use the
existing scope disposal/listener cleanup path and attempt all registered
cleanup operations before reporting failure.

## Open questions before implementation

- Which intrinsic element/interface mapping is public, and how are component
  refs typed when the child owns the physical element?
- Should a ref be available only in event/effect bodies, or is a dedicated
  `onReady` lifecycle block necessary for focus/measurement?
- Do route/layout refs need transfer semantics, or should they remain local to
  the component instance?
- What is the intended behavior when browser binding creation fails: retain a
  not-ready slot, surface an effect failure, or poison the browser scope under
  the existing trap policy?
- How should ref-producing elements interact with keyed remounts and retained
  row state? This needs a focused generation test before allowing refs there.

No implementation should begin until these points are resolved and the
logical-slot/physical-handle boundary is recorded in the B011 contract.

## Evidence and references

- [Solid compatibility ledger](solid-compatibility.md) records refs as an
  unimplemented part of the current composition surface and keeps Solid 2.0 as
  the behavior reference.
- [Generated browser bindings](browser-bindings.md) documents the existing
  scoped `Handle`, `Outcome<T>`, callback cleanup, borrowed-event expiry and
  disposal behavior that a ref adapter should reuse.
- [B011 composition backlog](burndown.md) tracks refs
  separately from the implemented typed children/callback slice.
- [Browser binding evidence](../../results/browser-bindings-checks.json) is the
  current lower-layer conformance record; it does not constitute GSX ref
  support.
