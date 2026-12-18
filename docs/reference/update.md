---
title: "update / Gandr"
description: "Reference for the bounded owner-controlled record update operation."
eyebrow: "LANGUAGE REFERENCE / REACTIVE OPERATIONS"
---

# update

Stage a validated record or bounded list replacement through a synchronous draft block.

## Syntax

`update(source) { draft => ... }` is supported for writable record signals with declared nested records whose string, boolean and integer leaves are bounded. The block may assign flat or nested fields, or use `+=`, `-=`, `++` and `--`.

String fields use the same owned representation as text signals:

```gsx
update(profile) { draft =>
    draft.display_name = "Ada Lovelace";
}
```

The source is seeded from its latest queued value. Ordinary reads through the source name remain committed until the normal flush boundary; reads and writes through `draft` see the temporary working record. Successful completion stages one replacement.

## Ownership and limits

Only the owner of a writable source may update it. Props and derived signals are read-only. The block cannot suspend, escape its draft, flush, update another source or nest another update. Indexed nested list paths, async drafts, property-level subscriptions, general collection stores and typed recovery are not part of this slice. Owned strings retain the existing 256-byte UTF-8 bound and are compared as part of whole-record equality.

See the [draft update concept](../learn/concepts/stores.md), [source-backed example](../../examples/reactivity/StoreUpdate.gsx) and [roadmap item](../design/release-plan.md).

## Nested record paths

Declared nested records support bounded leaf reads and writes through the
synchronous draft. For example, `draft.address.city` and
`draft.address.visits += 1` are valid when `Address` is a declared record with
supported leaf types. The outer record remains the dependency unit; this does
not add dynamic property subscriptions or indexed nested collection paths.

See [NestedDraft.gsx](../../examples/records/NestedDraft.gsx) for the complete
source-backed example.

## Whole nested members

The default synchronous profile also allows bounded nested value records. Replace a complete member, such as `draft.address = Address { city: "Boulder", active: true };`, or assign a supported leaf such as `draft.address.city`, within the update block. Whole-object dependencies remain in effect.

See the [nested record example](../../examples/records/NestedProfile.gsx), which passes the record to a live readonly child and replaces its address, and [NestedDraft.gsx](../../examples/records/NestedDraft.gsx) for supported nested leaf writes.

## Indexed flat-list drafts

For a bounded flat record list, an update may target one row:
`update(users) { draft => draft[index].active = value; }`. The index is read
once, checked against the list length and applied to a local draft before the
pending list is assigned. Whole-list/keyed reconciliation remains in control
of publication; nested lists, nested indexed paths and append/remove are not
part of this slice. An invalid index traps rather than exposing a recovery API.

See the [indexed draft example](../../examples/stores/IndexedDraft.gsx) for the complete
source-backed list and keyed-row preview.
