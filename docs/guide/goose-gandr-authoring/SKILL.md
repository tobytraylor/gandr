---
name: goose-gandr-authoring
description: Implement or review Goose and Gandr compiler, runtime, and server code using SDK ownership, buffer, layout, and diagnostic patterns. Use for code design and resource-sensitive changes, not ordinary documentation or website copy edits.
---

# Write Goose and Gandr code

Use the installed/pinned compiler's contracts. Read only the relevant cards:
`gandr guide profiles`, `gandr guide reactivity`, or `gandr guide diagnostics`.
For library work, inspect the matching Goose stdlib/package implementation
before inventing an equivalent. In Gandr, consult AGENTS.md and the existing
feature contract; a new optimization must not expand the public API by accident.

## Establish the contract

- Identify input owners, borrowed views, mutable outputs and retained state.
  Prefer `const u8[:]`/`const T&` for read-only borrowing. Copy when data must
  outlive its source; never hide that lifetime boundary behind a raw pointer.
- Validate untrusted data before publishing state. Use local candidates or a
  saved output length with rollback when appropriate. Keep bounds, nominal
  types, error locations and cancellation/stale-generation checks intact.
- Keep ordinary small values simple. Use caller-owned buffers or in-place
  initialization/reset when a large returned aggregate would introduce copies.
  Treat copy elimination as something to inspect, not something to assume.

## Choose storage deliberately

- Fixed arrays store their capacity inline. Include them when estimating the
  size of a struct, temporary, return value, closure/capture or array element.
  Avoid accidentally multiplying large defaults across owner/job tables.
- Resizable buffers are useful reusable storage, not proof of allocation-free
  operation. Clear/reuse them and reserve/resize when the required bound is
  known. Do not retain element references across growth or structural mutation.
- `root struct` fields have independent storage. Roots are noncopyable owners,
  passed by reference; they cannot be returned by value, nested as ordinary
  fields, put in arrays or serialized as a packed image. Use the actual
  serialization contract for eligible fields instead.
- Do not assume native and direct-Wasm stack/activation limits are equivalent.
  A native compile or run does not qualify a larger browser frame. Prefer
  reducing unnecessary aggregate copies to increasing a limit without evidence.

## Reuse SDK implementation patterns

- JSON/CSV borrow unchanged input; escaped or retained results use caller-owned
  output. Prefer direct JSON Reader decoding when no document tree is needed.
- Append unchanged spans in bulk. Pre-size bounded destinations and express
  remaining input/output bounds clearly, as the SDK Base64 loops do.
- Prepare byte-search sets outside repeated scans. Reuse `find_any`/`find_pair`
  before writing intrinsics. `simd fn` is backend-dependent multiversioning,
  not a guarantee of vectorization or browser SIMD.
- For suitable document trees, consider one node pool with compact links;
  for recycled identities, inspect SDK pools and preserve lifetime authority.
  Do not force those layouts onto unrelated application data.
- Keep fast paths separate from complete fallbacks. Shared Goose number parsing
  already has modern fast paths; do not duplicate it because a dependency has
  "fast" or "SIMD" in its name.
- C FFI must not reenter an already active Goose application image. Use the
  established host/event boundary; do not bypass runtime reentry guards.

## Get feedback and finish

Use `gandr check --diagnostics json` for projects. For compiler/library edits,
check the actual module entry with the pinned Goose toolchain. Read the code,
location, excerpt, expected/received types and hint; use `gandr guide CODE`
when that code has a card. Null metadata is not permission to invent provenance.

Choose the smallest meaningful runtime check for changed behavior. Inspect or
measure an optimization against a representative workload before claiming a
gain. Keep native/Wasm results separate. Do not add unchecked operations,
arbitrary capacities, broad test campaigns or repeated SDK/site packaging to
make a small implementation look thorough.

SDK examples to inspect as needed: `json.goose`, `csv.goose`, `base64.goose`,
`dictionary.goose`, `slot_pool.goose`, `slice_pool.goose`, and the root-struct/
serialization sections of the pinned reference. These are design precedents,
not measured agent-productivity results.

For a resource-sensitive review, consult
[SDK patterns and existing Gandr candidates](references/sdk-patterns.md).
These are investigation targets, not authorization to optimize unrelated code.
