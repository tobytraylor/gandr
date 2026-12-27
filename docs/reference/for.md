---
title: "For / Gandr"
description: "Retained keyed rendering in the first bounded GSX collection slice."
eyebrow: "COMPONENT REFERENCE"
---

# For

Retained keyed rendering in the first bounded GSX collection slice.

## Inputs and child block
The working profile uses For with each and a named keyed selector over bounded scalar records. A named live child block receives the current record. Follow the [KeyedUsers source](../../examples/reactivity/examples/KeyedUsers.gsx) for the exact accepted syntax.

## Identity
Keys are scoped to a list. Reordering preserves child-local state, DOM ranges and generation-checked handlers. Removed rows are disposed; new rows receive fresh identities. Duplicate-key commits are rejected transactionally.

## Tracking limits
Records contain integer, boolean and bounded owned UTF-8 string fields and are tracked as whole items. There are eight slots per list within the default 63-field page bound. A named key function may select one direct integer field or one direct bounded owned UTF-8 string field; string keys use validated live-byte equality. Other string fields participate in whole-record equality and update the retained row when their bytes change. Nested lists, reference fields, arbitrary key functions, writable field paths and async producers remain unsupported.

The generated `group_key` diagnostic accessor is integer-only for compatibility. Querying a text-key group asserts and fails closed; text-key consumers should use the normal rendered/state proof rather than a new public key accessor.

<!-- gandr:example {"ref":"ExampleNamedUsersPlayer"} -->

**`examples/reactivity/NamedUsers.gsx`**

```gsx
// B220: bounded keyed records with owned UTF-8 fields.
// Names participate in row equality while integer ids retain row identity.
struct User {
    id: i64,
    name: string,
    enabled: bool,
}

fn userKey(user: User) -> i64 { return user.id; }

fn UserRow(user: User) {
    return (
        <li>
            <strong>{user.name}</strong>
            <span> ({user.id})</span>
            <span>{user.enabled ? " enabled": " disabled"}</span>
        </li>
    );
}

fn App() {
    signal users = [
        User { id: 1, name: "Ada π", enabled: true },
        User { id: 2, name: "Grace & \"Hopper\"", enabled: true },
    ];

    return (
        <section>
            <h1>Named users</h1>
            <button
                onClick={
                    () => users = [
                        User {
                            id: users[0].id,
                            name: "Ada Lovelace 🪿",
                            enabled: users[0].enabled
                        },
                        users[1],
                    ]
                }
            >Rename first</button>
            <button
                onClick={() => users = [users[1], users[0]]}
            >Reverse</button>
            <button
                onClick={
                    () => users = [
                        User { id: 1, name: "Ada π", enabled: true },
                        User {
                            id: 2,
                            name: "Grace & \"Hopper\"",
                            enabled: true
                        },
                    ]
                }
            >Reset</button>
            <ul>
                <For each={users} keyed={userKey}>
                    {user =>
                        <UserRow user={user} />
                    }
                </For>
            </ul>
        </section>
    );
}
```
<!-- /gandr:example -->

This is the exact source-backed [named users example](../../examples/reactivity/NamedUsers.gsx).
It demonstrates a string field changing in place while integer keys retain row
identity and reordering keeps the existing rows.

The [keyed checkbox example](../../examples/reactivity/examples/KeyedCheckbox.gsx) applies the same
generation-checked identity rules to row-owned boolean checkbox state.

## Separate collection backend
The benchmark collection profile is an experimental alternative with runtime-sized rows, not a full superset of this ownership model. See [collections and identity](../learn/concepts/collections.md).


The private client-collection profile additionally has a stable-key async-row
shape with one i64 result, Loading, retained-content refresh and one lexical
Errored/retry boundary per row. This is separate from default resumable keyed
For; see [async collection rows](../design/async-collection-rows.md) for the
32-row bound and remaining lifecycle/store/SSR restrictions.
