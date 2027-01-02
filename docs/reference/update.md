---
title: "update / Gandr"
description: "Reference for the bounded owner-controlled record update operation."
eyebrow: "LANGUAGE REFERENCE / REACTIVE OPERATIONS"
---

# update

Stage a validated record or bounded list replacement through a synchronous draft block.

## Syntax

`update(source) { draft => ... }` is supported for writable record signals with declared nested records whose string, boolean and integer leaves are bounded. The block may assign flat or nested fields, or use `+=`, `-=`, `*=`, `/=`, `%=`, `++` and `--`.

String fields use the same owned representation as text signals:

```gsx
update(profile) { draft =>
    draft.display_name = "Ada Lovelace";
}
```

Write fields through the draft rather than assigning `profile.field` directly
in an event handler. Props and derived record aliases stay read-only; update
the owning writable source where the profile supports drafts.

The source is seeded from its latest queued value. Ordinary reads through the source name remain committed until the normal flush boundary; reads and writes through `draft` see the temporary working record. Successful completion stages one replacement.

## Ownership and limits

Only the owner of a writable source may update it. Props and derived signals are read-only. The block cannot suspend, escape its draft, flush, update another source or nest another update. Lists nested inside lists, async drafts, property-level subscriptions, general collection stores and typed recovery are not part of this slice. Owned strings retain the existing 256-byte UTF-8 bound and are compared as part of whole-record equality.

See the [draft update concept](../learn/concepts/stores.md), [source-backed example](../../examples/reactivity/StoreUpdate.gsx) and [roadmap item](/roadmap).

## Nested record paths

Declared nested records support bounded leaf reads and writes through the
synchronous draft. For example, `draft.address.city` and
`draft.address.visits += 1` are valid when `Address` is a declared record with
supported leaf types. The complete record still commits together. The default
synchronous compiler can skip unrelated DOM writes and simple memos built from
direct field reads. The synchronous list profile also supports indexed paths
into nested record leaves.

See [NestedDraft.gsx](../../examples/records/NestedDraft.gsx) for the complete
source-backed example.

## Whole nested members

The default synchronous profile also allows bounded nested value records. Replace a complete member, such as `draft.address = Address { city: "Boulder", active: true };`, or assign a supported leaf such as `draft.address.city`, within the update block. Whole-object dependencies remain in effect.

See the [nested record example](../../examples/records/NestedProfile.gsx), which passes the record to a live readonly child and replaces its address, and [NestedDraft.gsx](../../examples/records/NestedDraft.gsx) for supported nested leaf writes.

## Indexed record-list drafts

For a bounded record list, an update may target one row:
`update(users) { draft => draft[index].active = value; }`. The index is read
once, checked against the list length and applied to a local draft before the
pending list is assigned. Whole-list/keyed reconciliation remains in control
of publication; lists nested inside lists remain unsupported. An invalid index traps rather than exposing a recovery API.

See the [indexed draft example](../../examples/stores/IndexedDraft.gsx) for the complete
source-backed list and keyed-row preview.

The same transaction can assign nested record leaves, such as
`draft[selected].address.city = "Boulder"`. Indexes and field types are checked
before staging the whole list. See the
[nested collection draft example](../learn/concepts/stores.md#nested-fields-in-an-indexed-draft).


## Structural list operations

Inside a bounded synchronous list draft, use `draft.push(record)`,
`insert_at(draft, index, record)`, `remove_at(draft, index)`, or `draft.clear()`.
The inserted value is evaluated before shifting the tail. Insertion accepts an
index from zero through the current length; removal requires an existing index.
The eight-item capacity and key validity are checked before publication.

Keyed rows retain their local state when their keys survive a move. Removed
rows reject stale events, and reinserting the same key creates a fresh row.
See [structural list examples](../learn/concepts/stores.md#change-the-list-structure).

Declared record fields may also use an imported fieldless enum in the default
synchronous profile. Assign the matching nominal enum through the draft;
integers and unrelated enums cannot substitute for it.
