---
title: "Draft updates and collections / Gandr"
description: "Use bounded record drafts and the experimental client collection profile in Gandr."
eyebrow: "THE GANDR NOTEBOOK / STORES"
---

# Update structured state

Keep related fields in a record when they change together. In the first
example, **Update profile** increments the age and marks the profile active
in one update. Other readers see the new record after publication.

Use a scalar [`signal`](../../reference/signal.md) for a single editable value,
a record signal for related fields, and a supported
[keyed collection](collections.md) when rows need their own identity.

## A draft is a short update scope

The default compiler slice supports owner-controlled updates on flat record signals with integer, boolean and bounded owned UTF-8 string fields. A draft groups edits into one replacement record, so readers observe the changed fields together:

<!-- gandr:example {"ref":"ExampleStoresPlayer"} -->

**`examples/reactivity/StoreUpdate.gsx`**

```gsx
// First slice: owner-controlled draft updates for a flat record signal.
struct Profile { age: i64, active: bool }

fn App() {
    signal profile: Profile = Profile { age: 20, active: false };
    return (
        <section>
            <p>{profile.age}</p>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.age += 1;
                        draft.active = true;
                    }
                }
            >Update profile</button>
        </section>
    );
}
```
<!-- /gandr:example -->

The focused string-record source uses a typed child prop and a scoped draft:

<!-- gandr:example {"ref":"ExampleStringStorePlayer"} -->

**`examples/reactivity/StringStore.gsx`**

```gsx
// Focused proof: owned UTF-8 fields in a default flat record draft.
// This stays in the resumable default profile; it is not a collection store.
struct Profile { display_name: string, visits: i64, active: bool }

fn ProfileSummary(profile: Profile) {
    return (
        <p>{profile.display_name}</p>
    );
}

fn App() {
    signal profile: Profile = Profile {
        display_name: "Ada π",
        visits: 1,
        active: true,
    };

    return (
        <section>
            <ProfileSummary profile={profile} />
            <p>{profile.display_name}</p>
            <p>{profile.visits}</p>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.display_name = "Ada Lovelace 🪿";
                        draft.visits += 1;
                    }
                }
            >Update profile</button>
            <button
                onClick={
                    () => update(profile) {
                        draft =>
                        draft.display_name = profile.display_name;
                    }
                }
            >Keep profile</button>
        </section>
    );
}
```
<!-- /gandr:example -->

The draft starts from the source's latest queued value. Reads through the ordinary source name still see committed state until the normal flush boundary. Edits are checked as one replacement record and then staged for publication. The draft cannot suspend, escape, flush, update another source or nest another update.

## Nested record paths

The bounded synchronous owner profile also supports declared nested value
records. A nested string, boolean or integer leaf can be read and assigned
through the draft, while ordinary reads outside the draft remain committed.
Whole-record dependencies and queued-seed behavior are unchanged. This is
not a general property-subscription system: lists nested inside other lists,
async drafts and arbitrary helper/property tracking remain unsupported.

<!-- gandr:example {"ref":"ExampleNestedDraftPlayer"} -->

**`examples/records/NestedDraft.gsx`**

```gsx
struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }

fn App() {
    signal profile: Profile = Profile {
        address: Address { city: "Denver", active: false, visits: 0 }
    };
    return
    <section>
        <p>{profile.address.city}, {profile.address.active}, {
            profile.address.visits
        }
        </p>
        <button
            onClick={
                () => update(profile) {
                    draft =>
                    draft.address.city = "Boulder";
                    draft.address.active = true;
                    draft.address.visits = draft.address.visits + 1;
                }
            }
        >Update nested profile</button>
    </section>
    ;
}
```
<!-- /gandr:example -->

The [nested draft source](../../../examples/records/NestedDraft.gsx) is the
source of this example. It demonstrates leaf-path writes without implying
that nested lists or general field-level subscriptions are available.

The source-backed [Owner-controlled draft updates](../../../examples/reactivity/StoreUpdate.gsx) example displays the checked `StoreUpdate.gsx` source. The [owned string record](../../../examples/reactivity/StringStore.gsx) example shows the same contract with a live typed child prop and Unicode-capable owned text.

Bounded flat record lists also support indexed draft edits in the default
synchronous profile. `draft[index].field = value` evaluates the index once,
checks it before mutation and commits the edited list atomically. The
[indexed draft example](../../../examples/stores/IndexedDraft.gsx) retains keyed row
identity and row-local state; its [live demo](../../../examples/stores/IndexedDraft.gsx) shows
selection and per-row updates. Invalid indexes trap in this prototype rather
than silently recovering.

## Guarded reads

A boolean signal can gate a direct record-list member in a ternary or
short-circuit expression. The inactive read allows an out-of-range index.
Gandr rejects a write that would activate the bad index and keeps already
queued or published work.

Try showing the initial selection, then choose the first user and show it again.
[Guarded record selection example](/learn/examples/selected-record-projection)

## What this slice tracks

This profile tracks a whole record value. String fields use the existing bounded owned UTF-8 representation, including validation, staged draft writes and whole-record equality. Nested records expand to a bounded set of declared string/bool/i64 leaves, but do not provide general property-level subscriptions, lists nested inside lists, arbitrary collection stores or typed recovery. A changed record can invalidate its readers even when they use different fields.

The bounded keyed collection profile adds retained item identity and changed-item publication for the default bounded list slice. It is distinct from the experimental runtime-sized client collection profile used by Todo. Read the [keyed collection example](../../../examples/reactivity/examples/KeyedUsers.gsx), [Todo application](../../../examples/apps/todo/README.md) and [client collection contract](collections.md) for their separate bounds.

## Choose the right profile

Use a scalar [`signal`](../../reference/signal.md) when a value is replaced as one unit. Use a keyed collection when the browser needs retained rows and stable keys. Use the draft operation for a short synchronous owner update; fetches, waits and external effects belong outside the draft.

The roadmap tracks the remaining store work under [reactive stores](/roadmap), including projections, finer field tracking and broader ownership analysis.

## Nested value records

The default synchronous profile supports previously declared records as fields
of another record. A child can receive the outer record as a readonly prop and
read `user.address.city`. Replace a whole nested value or update a supported
declared leaf through an [`update`](../../reference/update.md) draft. See the
[nested-record example](../../../examples/records/NestedProfile.gsx) and [live demo](../../../examples/records/NestedProfile.gsx).

<!-- gandr:example {"ref":"ExampleNestedRecordsPlayer"} -->

**`examples/records/NestedProfile.gsx`**

```gsx
// Nested records are value types in the default synchronous profile.
struct Address { city: string, active: bool }
struct User { name: string, address: Address }

fn AddressView(user: User) {
    return (
        <p>{user.address.city}</p>
    );
}

fn App() {
    signal user = User {
        name: "Ada",
        address: Address { city: "Denver", active: true }
    };
    return (
        <main>
            <AddressView user={user} />
            <button
                onClick={
                    () => update(user) {
                        draft => draft.address = Address {
                            city: "Boulder",
                            active: true
                        };
                    }
                }
            >Move</button>
        </main>
    );
}
```
<!-- /gandr:example -->

Nested values are limited to four levels and 32 expanded leaf fields in this
first slice, and remain default-profile-only. Lists nested inside lists,
general property subscriptions and async/action/collection draft profiles
remain unsupported.

## Nested fields in an indexed draft

A bounded record list can update a nested leaf of the selected item. The two
writes below stage one list replacement; ordinary reads remain committed until
publication. Dependency tracking still treats the list as a whole.

<!-- gandr:example {"ref":"ExampleNestedCollectionDraftPlayer"} -->

**`examples/records/NestedCollectionDraft.gsx`**

```gsx
// A bounded synchronous collection can stage nested record leaf updates.
struct Address { city: string, active: bool }
struct User { id: i64, address: Address }

fn App() {
    signal selected = 0;
    signal users = [
        User { id: 1, address: Address { city: "Denver", active: false } },
        User { id: 2, address: Address { city: "Austin", active: true } }
    ];
    return (
        <main>
            <p>{users[selected].address.city}</p>
            <p>{users[selected].address.active}</p>
            <button onClick={
                () => update(users) {
                    draft => draft[selected].address.city = "Boulder";
                    draft[selected].address.active = true;
                }
            }>Update nested item</button>
        </main>
    );
}
```
<!-- /gandr:example -->

This supports nested records inside a bounded synchronous list, rather than
lists nested inside other lists. General property subscriptions, dynamic list
shapes and async/action collection drafts remain outside this profile.


## Change the list structure

The same synchronous draft can append, insert, remove, or clear records using
ordinary Goose collection operations. Changes publish as one list replacement.
The default list holds at most eight items; the controls keep this example
within that bound.

<!-- gandr:example {"ref":"ExampleCollectionStructurePlayer"} -->

**`examples/reactivity/CollectionStructure.gsx`**

```gsx
// Bounded synchronous drafts can append matching records and remove by index.
struct User { id: i64, active: bool }

fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: false }];
    return (
        <main>
            <p>{users.len}</p>
            <p>{users[0].id}</p>
            <button disabled={users.len >= 8} onClick={() => update(users) {
                draft =>
                draft.push(users[0]);
            }}>Duplicate first</button>
            <button disabled={users.len <= 1} onClick={() => update(users) {
                draft =>
                remove_at(draft, 0);
            }}>Remove first</button>
        </main>
    );
}
```
<!-- /gandr:example -->

<!-- gandr:example {"ref":"ExampleCollectionInsertPlayer"} -->

**`examples/reactivity/CollectionInsertDraft.gsx`**

```gsx
// Structural draft insertion shifts rows while preserving keyed identity.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn UserRow(user: User) {
    signal clicks = 0;
    return
    <li>
        <span>{user.id}</span>
        <button onClick={() => clicks++}>{clicks}
        </button>
    </li>
    ;
}
fn App() {
    signal users = [User { id: 1, active: true }, User { id: 2, active: true }];
    return (
        <main>
            <button
                disabled={users.len >= 3}
                onClick={
                    () => update(users) {
                        draft => insert_at(
                            draft,
                            1,
                            User { id: 3, active: true }
                        );
                    }
                }
            >Insert key 3</button>
            <For each={users} keyed={userKey}>
                {user =>
                    <UserRow user={user} />
                }
            </For>
        </main>
    );
}
```
<!-- /gandr:example -->

<!-- gandr:example {"ref":"ExampleCollectionClearPlayer"} -->

**`examples/reactivity/CollectionClearDraft.gsx`**

```gsx
// A bounded list draft can clear all rows transactionally and repopulate later.
struct User { id: i64, active: bool }
fn userKey(user: User) -> i64 { return user.id; }
fn UserRow(user: User) {
    signal clicks = 0;
    return
    <li>
        <span>{user.id}</span>
        <button onClick={() => clicks++}>{clicks}</button>
    </li>
    ;
}
fn App() {
    signal users = [User { id: 1, active: true }];
    return
    <main>
        <button onClick={() => update(users) { draft => draft.clear(); }}>Clear rows</button>
        <button
            disabled={users.len > 0}
            onClick={
                () => update(users) {
                    draft => draft.push(User { id: 1, active: true });
                }
            }
        >Repopulate key 1</button>
        <For each={users} keyed={userKey}>
            {user =>
                <UserRow user={user} />
            }
        </For>
    </main>
    ;
}
```
<!-- /gandr:example -->

Click a row's counter before inserting another key: its count stays with the
same key after its position changes. Clearing retires the old rows; repopulating
the same key creates fresh local state. These operations retain whole-list
tracking and do not introduce nested lists, async drafts, or unbounded storage.


## Direct field output

A record update still commits the complete record atomically. Direct scalar
field reads can avoid unrelated DOM writes: changing `profile.age` does not
rewrite the output that reads only `profile.name`. Mixed expressions and
opaque reads keep conservative whole-record invalidation. Direct nested scalar
paths use the same changed-field filter. In the default synchronous profile,
a memo such as `signal localZip = profile.home.zip - 80000;` also skips
evaluation when only a sibling field changes.

Try Age, Name, then Offset. The last two outputs combine record and scalar
inputs, so an Offset change must still refresh them.

<!-- gandr:example {"ref":"ExampleRecordLeafUpdatesPlayer"} -->

**`examples/reactivity/LeafTracking.gsx`**

```gsx
// Bounded record-leaf invalidation keeps direct sibling reads independent.
struct Profile { name: string, age: i64 }

fn App() {
    signal profile = Profile { name: "Ada", age: 37 };
    signal offset = 0;
    return (
        <main>
            <button onClick={() => profile = Profile { name: profile.name, age: profile.age + 1 }}>Age</button>
            <button onClick={() => profile = Profile { name: "Bea", age: profile.age }}>Name</button>
            <button onClick={() => offset++}>Offset</button>
            <p>{profile.name}</p>
            <p>{profile.age}</p>
            <p>{profile.age + offset}</p>
            <p>{offset > 0 ? profile.age : profile.age}</p>
        </main>
    );
}
```
<!-- /gandr:example -->


### Nested paths

The compiler distinguishes full paths even when they share a record type:
`profile.home.city` and `profile.office.city` can update independently. A
complete record replacement still commits atomically; all changed fields are
compared before publication. These buttons replace the entire example record,
so a later replacement can also restore values changed by a previous button.

<!-- gandr:example {"ref":"ExampleNestedRecordLeafUpdatesPlayer"} -->

**`examples/reactivity/NestedLeafTracking.gsx`**

```gsx
struct Address { city: string, zip: i64 }
struct Profile { home: Address, office: Address, active: bool }

fn App() {
    signal profile = Profile {
        home: Address { city: "Boulder", zip: 80302 },
        office: Address { city: "Denver", zip: 80202 },
        active: true
    };
    signal localZip = profile.home.zip - 80000;
    return (
        <main>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Golden", zip: 80302 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: true
                }
            }>Home city</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80401 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: true
                }
            }>Home zip</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80302 },
                    office: Address { city: "Golden", zip: 80202 },
                    active: true
                }
            }>Office city</button>
            <button onClick={
                () => profile = Profile {
                    home: Address { city: "Boulder", zip: 80302 },
                    office: Address { city: "Denver", zip: 80202 },
                    active: false
                }
            }>Deactivate</button>
            <p>{profile.home.city}</p>
            <p>{profile.home.zip}</p>
            <p>{profile.office.city}</p>
            <p>{profile.active}</p>
            <p>{localZip}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

The compiler reserves at most 64 path tokens in a compilation. Additional paths
keep whole-record invalidation, preserving correctness with less filtering.
Effects, indexed selections, async views and keyed row memos keep their
existing dependency rules.
