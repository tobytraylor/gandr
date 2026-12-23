# Fixed-state framed resumption

The generated GSX fixed-state resumption slice uses Goose's canonical `to_bytes` and
`from_bytes` image format. Native producers emit the complete ULEB-framed
`to_bytes(State[1])` image. Generated clients request it through the versioned
`host_copy_frame_v1(destination:u8[:]) -> i64` import; the destination length is
the host's hard bound and a failed or oversized copy returns zero without a
partial write.

After `_start`, the client allocates a bounded buffer of
`bytes_of(image).len + 10`, copies the frame, and verifies framing with
`from_bytes<State[>..]>`. It requires a successful decode, exactly one element,
and the generated model's `valid` predicate before assigning the image or
starting owner restoration, refs, DOM publication, effects, or tasks. The
protocol has no raw-state fallback and the import name is versioned so an old
host cannot silently feed an unframed payload.

This increment covers generated normal GSX, async-view, and actions clients
with fixed, verifier-eligible `State[1]` profiles only. Legacy handwritten
interop clients and dynamic collections are separate profiles and are not
covered by this bridge change. It does not widen dynamic collections or
introduce a public authoring API. The focused proof uses an imported fieldless
enum and owned UTF-8 signal with effects. It emits native initial,
enum-changed, text-changed, and schema-invalid frames, then checks valid effect
output, enum/UTF-8 corruption, schema rejection, empty/truncated framing, and
oversize rejection. Invalid cases produce no stdout or host callbacks before
activation. `snapshot_size()` reports the framed `to_bytes` length, while state
export uses the same framed bytes.

The proof persists these exact inputs under `build/state-frames/` and records
their expected verdicts in `cases.json`, so a host integration test can reuse
the native-produced frames without duplicating corruption or truncation logic.

The proof uses a minimal generated Wasm host harness. Production
`solid-bridge.js` integration and DOM event/flush evidence are a separate
host-worker step; this compiler slice does not claim that bridge migration.

## Reuse and evidence

Reuse the pinned Goose toolchains’ `to_bytes`/`from_bytes` verifier and the
existing model-validity predicates; keep the JavaScript host a bounded byte
copy. The December20 review consulted [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index); no additional package
is needed for this compiler boundary. General variable-sized application state
and the separate handwritten interop/customer/graph profiles are outside it.

The canonical source checks are recorded in
`build/dec20-state-frames/root-checks/report.json`; the matched stock CLI source
probe is `build/dec20-state-frames/stock-probe/report.json`. These are local source
qualification, not a new public SDK release or performance comparison.
