---
title: "For / Gandr"
description: "Retained keyed rendering in the first bounded GSX collection slice."
eyebrow: "COMPONENT REFERENCE"
---

# For

The default bounded profile accepts an optional static empty state:

```gsx
<For each={users} keyed={userKey} fallback={<li>No users yet</li>}>
    {user => <UserRow user={user} />}
</For>
```

The fallback is one intrinsic element with literal content and attributes. It
has no component state or event handlers, and its root `hidden` attribute belongs
to the compiler. It becomes visible when the committed list is empty, including
after clearing the list; adding rows hides it. This differs from [`Loading`](loading.md), which
handles the absence of an async value. Stateful fallbacks remain unsupported. Bounded two-level nesting is described
below. Integer key functions may read nested owned record fields; see
[computed keyed keys](https://github.com/tobytraylor/gandr/blob/main/docs/design/computed-keyed-keys.md) for the bounded expression
rules and native/Wasm proof.

Retained keyed rendering in the first bounded GSX collection slice.

## Inputs and child block
The working profile uses For with each and a named keyed selector over bounded scalar records. A named live child block receives the current record. Follow the [KeyedUsers source](../../examples/reactivity/examples/KeyedUsers.gsx) for the exact accepted syntax.

A static child can receive the list as `fn Users(users: User[>..])` and render
its `For`. Pass a named source or another readonly list prop; edits stay with
the original owner. This preserves keyed state and dependencies through static
component boundaries and retains the default eight-row limit. Assigning or
draft-updating the child prop is rejected. Readonly list props also work through synchronous keyed children; the source
owner retains mutation authority. Async, action, stream and experimental
collection list props remain unsupported.

## Identity
Keys are scoped to a list. Reordering preserves child-local state, DOM ranges and generation-checked handlers. Removed rows are disposed; new rows receive fresh identities. Duplicate-key commits are rejected transactionally.

## Tracking limits
Records contain integer, boolean, nested owned record and bounded owned UTF-8 string fields and are tracked as whole items. Flat lists have eight slots. Nested lists have two levels with two slots per
list, within the same 63-field page bound. A named key function may select one direct integer or bounded UTF-8 string field, or use bounded integer arithmetic over owned record paths; string keys use validated live-byte equality. Other string fields participate in whole-record equality and update the retained row when their bytes change. Deeper or runtime-sized resumable lists, array-valued record fields, reference
fields, arbitrary key functions and async producers remain unsupported.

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
For; see [async collection rows](https://github.com/tobytraylor/gandr/blob/main/docs/design/async-collection-rows.md) for the
32-row bound and remaining lifecycle/store/SSR restrictions.

## Bounded nested lists

A keyed row may own a list seeded with [`untrack([...])`](untrack.md) and render another `For`,
including through a readonly component prop. Each inner key belongs to its parent
lifetime. Reorder retains inner DOM and local state. Removing a parent revokes
its children; reinserting the same keys creates fresh child generations.

The synchronous default slice allows two levels, two rows per participating
list and at most sixteen specialized groups, subject to the existing 63-field
page bound. A transaction exceeding capacity rejects before slot mutation.
Named source lists remain owned by their declaring component; list props are
readonly aliases. Cross-keyed-owner callbacks, dynamic factories, async nested
producers and deeper lists remain unsupported.

See [the source group](/learn/examples/computed-keys) and
`examples/reactivity/NestedKeyed.gsx`. Its focused native SSR/O2 Chromium check
covers parent and child reorder/remount, stale events, input identity and
capacity rejection. This does not qualify runtime-sized collection SSR.
