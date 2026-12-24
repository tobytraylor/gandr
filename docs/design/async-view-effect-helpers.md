# Helper effects in private async views — B008

December23 bounded increment, qualified in the focused native/Wasm/browser lane. The existing effect form
can call ordinary synchronous Goose helpers in a private, single-owner
`--async-view` component. This reuses the default effect body emitter and the
async view's capability support module; it adds no effect syntax or host API.

## Admitted profile

The effect trigger and helper arguments are `i64`, `bool` or bounded owned UTF-8 strings. String arguments are passed to ordinary Goose helpers as borrowed `const u8[:]` slices; generated temporaries retain their values through the synchronous call. Helper names are
ordinary functions in the file passed to `--support`. The compiler uses the
same explicit `--support-namespace`, or the async profile's derived default
namespace, for both the capability adapter and effect calls. Generated native
model and browser client imports agree on that namespace. Goose checks the
generated calls against the actual support functions.

This increment requires one static owner. Cleanup locals/blocks, additional
component instances, children slots, UI or keyed boundaries, actions, server
functions and streaming composition remain rejected. Existing print-only
effects keep their previously supported profile combinations. Ordinary
synchronous cleanup and its owned captures are unchanged.

## Publication and lifetime

Native SSR completes the initial computations and renders their state without
calling effect helper bodies. Browser activation performs the initial apply
against the restored, committed view. A helper therefore sees the same DOM
that corresponds to its trigger value.

Pending refresh retains the previous coherent frame and does not call a
helper for a tentative result. After successful publication, DOM writes precede
helper calls. Equal committed trigger values suppress repeated applies. A
failed attempt retains the prior view, and disposal prevents later task
completions from calling helpers. This is synchronous apply behaviour, not an
asynchronous cleanup or resource replacement protocol.

## Reuse and qualification

Both Goose library directories were checked. Their listed caller-driven task
planner does not supply compiler effect lowering or Gandr's held-frame
publication contract; its actual source fetch was unavailable. No package
compatibility or license claim is made and no dependency is added. Reuse the
existing effect emitter, canonical task scope and generated async client.

The [source viewer](/learn/examples/async-view-effect-helpers) shows the canonical
component, functions and support module under `examples/async_effects`.
`tests/async_view_effect_helpers.py` and `.mjs` pass native SSR and actual
generated Wasm in Chromium/Firefox. At each helper call the test observes the
already-published DOM. It also verifies initial effects without refetch or DOM
rewrites, held/equal refreshes, failed-attempt retention, successful retry,
disposal, and source-located rejection with byte-identical output preservation.

Both explicit and derived support namespaces compile. Existing synchronous
cleanup and async callback/print-effect regressions pass. Qualification is under
`build/dec23-release/B008/`; no full-suite or general B008 completion is claimed.

The current [Solid 2 migration guide](https://docs.solidjs.com/migration/from-solid-1/#split-effects-into-compute-and-effect-phases)
was rechecked for the tracked compute/untracked apply boundary. Gandr keeps
its existing trailing-block syntax and explicit synchronous cleanup contract;
this increment adds neither removed lifecycle helpers nor asynchronous cleanup.


## December24 bounded string increment

The [string helper example](/learn/examples/async-view-string-effects) uses a
string trigger, a literal string argument and integer/boolean helper paths.
Canonical owned-text comparison suppresses equal text by live bytes, including
empty strings; different program-local handles do not force another apply.
`async_values::same` forwards to the existing `owned_text::same` implementation.
No text layout, serialized state or wire format changes.

Native SSR remains effect-inert. Actual generated O2 Wasm in Chromium/Firefox
verifies DOM snapshots captured at each helper call, retained pending/failure
views, retries, equal Unicode/empty suppression, 256-byte text, and disposal with
late-completion suppression. Native-generated images with invalid UTF-8,
out-of-range length or noncanonical tail bytes are rejected before effects or
fetching. Source/type/profile rejections preserve valid generated outputs.
Evidence: `tests/async_view_string_effects.py` and
`build/dec24-three-hour/B008/qualification.json`.

This increment still requires a private static single owner with synchronous
helper applies. Cleanup captures, records, UI/dynamic ownership, actions, server
functions and streaming remain excluded. Browser fetches are controlled by the
proof; this is not production HTTP or complete effect/lifetime conformance.
