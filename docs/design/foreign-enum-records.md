# Foreign enum fields in bounded record adapters

This is a bounded B009 extension for imported Goose records whose fields
include previously declared, fieldless nominal enums. It applies to the
default synchronous adapter and standalone `--async` record adapters. The
`--async-view`, actions, collections and public RPC profiles remain gated for
these foreign adapters; their codecs and ownership boundaries are not widened
by this slice. Authored record declarations have a separate, qualified private
async-view enum-cell path; that does not make foreign enum-record adapters
available to async-view.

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
`tests/async_foreign_enum_records.py` executes the same conformance program
natively and in actual Wasm. It checks the exact ordinal/Unicode result,
independent malformed flat and nested enum cells, nominal mismatch and the
async-view exclusion. A full payload store failure preserves all prior object
cells and live text bytes. A separate helper with two text fields, including
`f0`, exercises collision-free indexed temporary names.

## Reuse assessment

Awesome Goose and Goose Index were consulted through the existing ecosystem
review. Neither provides a compatible nominal-record adapter or bounded
owned-payload conversion for Gandr's native/Wasm task frames. The appropriate
reuse is Gandr's current imported-record metadata, enum member tables, and
B003 payload store; adding another package or enum representation would
duplicate the boundary and risk mismatched native/browser semantics.
