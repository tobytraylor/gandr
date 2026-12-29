# SDK patterns and Gandr audit candidates

Source review against pinned Goose v2026.6; candidates below are unmeasured.
Read this when reviewing resource-sensitive code, not for every small edit.

## Examples in the SDK

| SDK source | Pattern to inspect |
| --- | --- |
| `stdlib/json.goose` | Borrow ordinary strings, use shared escaped-string storage, build document nodes in one pool, and decode directly with Reader when no tree is needed. |
| `stdlib/csv.goose` | Borrow input fields and reuse the caller's per-record field buffer. |
| `stdlib/base64.goose` | Resize output before direct stores; roll back output length on invalid input; keep bounds visible to optimization. |
| `stdlib/dictionary.goose` | Reserve known capacity and respect reference invalidation during growth/deletion. |
| `stdlib/slot_pool.goose`, `slice_pool.goose` | Inspect existing allocation/reuse machinery before writing another pool; retain the caller's lifetime/stale-authority contract. |
| `docs/reference.md`, root/serialization sections | Roots own independently stored fields and have no packed image; eligible arrays/fields use the verified serialization API. |

Large inline fields multiply when structs are default-initialized, returned,
captured or placed in tables. Consider in-place initialization/reset and
caller-owned workspaces when copies are unnecessary. Do not turn this into a
blanket prohibition on small value types, or claim the same stack lowering on
native and direct Wasm without checking the affected program.

## Existing Gandr candidates

- **LSP edits:** prefix/replacement/suffix assembly followed by copying the
  temporary back may be worth reviewing. Preserve overlap/multi-edit order,
  input bounds and failure atomicity; source shape alone is not proof of a
  costly runtime copy.
- **Native output:** contiguous header/body/chunk assembly copies bytes for a
  sound asynchronous ownership reason. Scatter/gather can only help if borrowed
  memory remains alive until the libuv write completes and cleanup remains exact.
- **HTTP headers:** strict framing scan, pico syntax parsing and later field
  scans are potential repeat work. Fuse/cache only with equivalent malformed,
  incomplete and duplicate-field handling. Keep this under B357/B247.
- **Gzip output:** scratch-to-slot copies make bounded borrowed deltas explicit.
  A direct output API is a candidate only if the package can preserve bounds,
  rollback and the host's copy-before-next-call lifetime.
- **SSR images:** a one-element array around ordinary state may be required by
  the array serialization API. Never replace it with a packed root-struct image.

Change only a justified target. Use one focused correctness case plus relevant
copy/allocation/code-generation or workload evidence. Do not infer agent
productivity, memory safety or speed from the style of the source alone.
