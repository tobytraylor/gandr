# Imported enum effect triggers

The default synchronous effect profile accepts imported fieldless enum signals
as effect triggers. The enum remains nominal and is stored in the generated
state using its imported type; effect equality compares the enum value directly,
so assigning the same member is suppressed. Native SSR remains inert, while
browser resume validates enum cells before activation. This is a bounded
extension of the existing `effect(trigger) { value => ... }` syntax.

The source-backed proof is `examples/server_enums/EnumEffect.gsx` with the
pinned `messages::Locale` enum. It checks native state creation, actual Wasm
resume/event/flush, DOM-before-effect ordering, equal-member suppression,
disposal, rejection of a corrupted resumed schema image, and fail-closed
rejection of a corrupted enum tag. The checked framed restore path rejects an
invalid tag with `resume() == false` before any DOM or effect output. The
existing native record-enum decoder separately rejects invalid enum tags. Cleanup handles and
additional cleanup arguments remain i64/bool and bounded owned UTF-8 as
previously specified; enum cleanup payloads are not added.

## December20 source correction

Generated GSX clients now verify framed state with Goose `from_bytes` before
typed assignment. The focused enum proof rejects an invalid native enum tag
with `resume() == false`, zero DOM writes and zero effect output. The raw-copy
trap described below records the earlier SDK14 behavior, which remains the
currently running local SDK until the next batched publication. See
[state-frames.md](state-frames.md) and
`build/dec20-state-frames/root-checks/report.json`. This does not add variable
state or migrate the separate handwritten legacy interop profiles.

## Checked state images — historical raw-image investigation

The following records the original raw-image failure and the protocol design
that resolved it. Raw copying is no longer current for generated GSX clients;
`emit_frame_restore` now uses the checked framed path described above.

The enum proof exposed a protocol boundary rather than an enum-specific
validation bug. The former resume path copied a raw `bytes_of(State[1])`
image into typed Wasm storage and only then calls `model::valid`. A corrupt
enum tag can therefore trap while the typed value is being read before
`valid` could return `false`. That behavior was fail-closed (no DOM or
effect output), but it was not typed rejection.

At the time, this migration was unimplemented. It was a protocol change, not a
local raw offset check. The pinned Goose `to_bytes`/`from_bytes` pair is the canonical
checked mechanism: `to_bytes` produces a framed image and `from_bytes` checks
framing, tags, lengths and links before materializing the value. The pinned
`binary` library intentionally handles unrelated external formats and offers
no State-layout reflection or generic validator. No enum byte offsets should
be guessed or hard-coded.

### Current raw-image inventory

The migration boundary is broader than the enum example:

- `packages/compiler/emit.goose` emits `host_copy_state(State&, size)`,
  copies raw bytes directly into `image`, and exposes raw `snapshot_size()`.
  `packages/compiler/async_view.goose` and the generated client in
  `packages/compiler/actions.goose` repeat that contract.
- `packages/compiler/routes.goose` embeds interactive route state with
  `bytes_of`; `packages/server/application.goose`,
  `packages/server/site_application.goose`, and the development module/page
  templates base64-encode those raw bytes into `solid-state`.
- `packages/browser/solid-bridge.js`, `resume-bridge.js`, and the reload path
  decode `solid-state` and implement raw `host_copy_state` copying. The CLI
  has no independent State serializer callsite; it launches the generated
  client/server assets, so its packaging and launcher checks must consume the
  bumped bridge protocol rather than preserve a second format.
- Focused builders and fixtures under `scripts/` and `tests/` write raw
  `bytes_of(State[1])` images, while browser harnesses mock the same raw
  `host_copy_state` ABI. The affected families include effects, callbacks,
  records, keyed state, async views, server boundaries, routes and forms;
  `rg 'bytes_of\\(' packages scripts tests` is the auditable inventory.

### Proposed single protocol

Introduce one versioned checked-state protocol (no permanent raw/framed
compatibility modes):

1. Native SSR and every state-producing template serialize the exact
   `State[1]` with `to_bytes`, not `bytes_of`. The generated client and bridge
   advertise the bumped state-protocol/schema version in their existing
   generated manifest/handshake.
2. After Wasm `_start` has initialized its allocator/runtime, but before any
   DOM writes, ref activation, effect execution or task start, the client
   obtains the framed byte length under a bounded size contract and copies the
   frame into an owned byte buffer. Negative, zero-invalid, over-capacity and
   short/long-copy results are rejected without mutating the typed image.
3. The client calls `from_bytes<State[>..]>` and requires `ok` plus exactly one
   element. Only then does it assign `image[0]`, run generated `valid`, restore
   owned runtime state and activate the normal no-refetch resume path. Existing
   guarantees remain: zero initial DOM writes, DOM-before-effects, coherent
   cancellation, and disposal/ref cleanup.
4. Malformed framing, invalid enum/boolean tags, schema/version mismatch,
   oversize frames and failed `valid` checks return a rejected resume with no
   DOM/effect/task/ref side effects. The bridge must retain recoverable failure
   diagnostics without exposing a partially decoded State.

The proposed fixed-state bound is `bytes_of(image).len + 10`, evaluated after
`_start` on the client's existing zero-initialized `State[1]`. Ten bytes cover
the canonical ULEB128 length prefix. This derives the payload size from Goose
without duplicating its layout rules or calling `model::initial()` in the
browser. A bounded owned byte buffer receives the frame; negative, oversized
or inconsistent copy lengths reject before decoding. The exact host import
signature and protocol handshake remain to be implemented together. Dynamic
collection state and variable-size resumption remain B019/out of scope; every
profile admitted to the checked protocol must prove that its State is a Goose
`VerifiableElem` image.

### Evidence and status

Disposable probes in `/tmp/gandr-enum-framed` demonstrate the mechanism without
changing Gandr. A native EnumEffect `State[1]` framed by `to_bytes` decoded in
actual pinned Wasm with `from_bytes`; corrupting the single changed enum byte
returned typed `false`. A generated nested Profile/Address State with owned
UTF-8 city text also decoded in Wasm, including a longer Unicode replacement;
both fixed-state frames were 578 bytes. The same frame decoded successfully in
a separately generated model namespace, showing namespace-independent framed
compatibility for identical schemas.

These are interoperability probes, not an implementation or migration claim.
The remaining design decisions are the exact protocol version/handshake field,
the bounded host-copy contract, and the complete audit of State profiles for
`VerifiableElem` eligibility. The migration should be implemented as one
matched compiler, server/template, browser bridge, CLI packaging and fixture
wave, followed by corruption/oversize/no-side-effect tests for every admitted
profile; no raw fallback should remain after that wave.

### December 20 fixed-model qualification

Additional disposable probes under `/tmp/gandr-state-audit` exercised actual
native frames with the pinned Wasm decoder:

| Generated model | Framed bytes | Checks |
| --- | ---: | --- |
| Scalar effects | 138 | Decode, one element, generated validity |
| Text/record effects | 298 | Decode, one element, generated validity |
| Nested owned text | 578 | Decode, one element, generated validity |
| Keyed records | 818 | Decode, one element, generated validity |
| Actions model | 834 | Decode, one element, generated validity |
| Initial Loading boundary | 121 | Decode and one element; incomplete initial state was not validity-qualified |
| Completed nested async view | 322 | Decode, one element, generated validity |

These models contain fixed scalar, text, record, list and boundary storage;
dynamic owner/job structures are not part of their resumed model image. The
successful `from_bytes` builds establish eligibility for these concrete
models, not every possible generated program.

The bounded enum loader separately checks valid, truncated, oversized,
corrupt-tag and decoded-empty frames. The empty canonical frame exercises the
decoded element-count check; a two-element frame exceeds this model's bound
and only exercises early size rejection. The probe has no DOM, task, ref or
effect imports: it proves zero stdout and no typed-state assignment on failure,
not complete activation isolation. Successful loading temporarily holds the
frame buffer and a separate decoded state alongside the static image; peak
allocation still needs qualification in the integrated client.

Reuse decision: retain pinned Goose's checked serialization builtins rather
than introduce another codec or mirror C layouts. The pinned serialization
design/specification and stdlib implementation were inspected alongside the
existing [ecosystem review](ecosystem-integration-review.md); both
[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were reconsulted. No new
package dependency or upstream Goose defect is implied by this Gandr protocol
migration.
