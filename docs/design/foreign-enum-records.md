# Foreign enum fields in bounded record adapters

This is a bounded B009 extension for imported Goose records whose fields
include previously declared, fieldless nominal enums. It applies to the
default synchronous adapter and standalone `--async` record adapters. A
bounded private static `--async-view` extension is now qualified by the focused
native/Wasm owner and client-bridge proof; it reuses the same converters without
changing the public wire boundary. Actions, collections and public RPC remain
gated for these foreign adapters. Authored record declarations have a separate,
qualified private async-view enum-cell path.

## Mapping contract

Enum cells are represented internally by their validated ordinal. Before a
foreign helper receives a record argument, the adapter maps each ordinal to
the declared nominal enum member. An unknown ordinal is a structured invalid-value failure. Empty enum
signatures reject during source analysis; no integer cast is used to satisfy
the nominal Goose parameter. On a foreign record result, the adapter maps the
nominal member back to its declared ordinal and validates it before assembling
the owned Gandr record.

The conversion is recursive for the already-admitted acyclic record shape.
Child records and bounded text values are materialized before their parent,
and temporary names are indexed rather than derived only from field names.
Result conversion restores payload `count` and `used` when a child, enum,
text-capacity, or parent allocation fails. This is the existing bounded
conversion rollback boundary, not a general transaction or arena reclamation
promise.

## Bounds and profiles

The existing limits remain unchanged: at most two nested levels and eight
scalar leaves in standalone async imported-record paths, the default profile's
existing depth/expanded-leaf checks, 64 program-local payload objects, an 8
KiB text arena, and 256 UTF-8 bytes per owned text value. Enum mapping adds no
state fields, payload class, wire tag, ABI version, or runtime-global table;
it reuses compiler record/enum metadata and the existing ordinal cells.

Nominal declarations must match exactly. Same-shaped enums from different
declarations are not interchangeable. Empty enums are not representable in a
frame signature and remain diagnosed by the existing signature checks.
Already-admitted nested imported results use the same conversion. Public
nested server-function signatures remain rejected; no RPC codec changes.

[ForeignEnumRecords.gsx](../../examples/async_imports/ForeignEnumRecords.gsx)
and [enum_record_bridge.goose](../../examples/async_imports/enum_record_bridge.goose)
exercise cold/warm conversion and retain a nested record across two awaits.
`tests/async_foreign_enum_records.py` executes the standalone conformance
program natively and in actual Wasm. It checks the exact ordinal/Unicode result,
independent malformed flat and nested enum cells, nominal mismatch and the
actions/collections gates with valid controls and unchanged output on rejection. A full payload store failure preserves all prior object
cells and live text bytes. A separate helper with two text fields, including
`f0`, exercises collision-free indexed temporary names.

The private async-view source is
[ForeignEnumView.gsx](../../examples/async_imports/ForeignEnumView.gsx), with
[its functions](../../examples/async_imports/ForeignEnumViewFunctions.gsx).
`tests/async_foreign_enum_view.py` and `.mjs` execute native and portable Wasm
owner validation and the generated client through the existing bridge. The
client restores the actual native frame without refetch or initial text writes,
retains the view while pending, publishes cold-to-warm enum/count changes, and
aborts pending work at disposal before suppressing late writes. The owner proof
rejects malformed wrapper child handles and nested enum ordinals before a first
publication. Capacity failure preserves the prior object and text-byte prefix.
These are one-owner native/Wasm checks with a minimal DOM host, not a claim of
full-browser or dynamic/multi-owner qualification. Public enum-record RPC
signatures and private-code separation regressions remain passing.

## Reuse assessment

Awesome Goose and Goose Index were rechecked December23. No listed package
supplies Gandr's nominal native/Wasm task-frame adapter. The owned-struct JSON
mapper is a different boundary; its directory entry requires native C++ and
its source/license fetch was unavailable, so compatibility is unqualified.
No library is adopted. Reuse Gandr's current imported-record metadata, enum
member tables and B003 payload store rather than add another enum
representation. This continues the [ecosystem review](ecosystem-integration-review.md).
