---
title: "Draft updates and collections / Gandr"
description: "Use bounded record drafts and the experimental client collection profile in Gandr."
eyebrow: "THE GANDR NOTEBOOK / STORES"
---

# Structured state with explicit ownership.

Gandr keeps ordinary reads committed and makes structured writes explicit through a scoped draft.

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
not a general property-subscription system: indexed nested list paths, async
drafts and arbitrary helper/property tracking remain unsupported.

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

## What this slice tracks

This profile tracks a whole record value. String fields use the existing bounded owned UTF-8 representation, including validation, staged draft writes and whole-record equality. Nested records expand to a bounded set of declared string/bool/i64 leaves, but do not provide general property-level subscriptions, indexed nested list paths, arbitrary collection stores or typed recovery. A changed record can invalidate its readers even when they use different fields.

The bounded keyed collection profile adds retained item identity and changed-item publication for the default bounded list slice. It is distinct from the experimental runtime-sized client collection profile used by Todo. Read the [keyed collection example](../../../examples/reactivity/examples/KeyedUsers.gsx), [Todo application](../../../examples/apps/todo/README.md) and [client collection contract](collections.md) for their separate bounds.

## Choose the right profile

Use a scalar [`signal`](../../reference/signal.md) when a value is replaced as one unit. Use a keyed collection when the browser needs retained rows and stable keys. Use the draft operation for a short synchronous owner update; fetches, waits and external effects belong outside the draft.

The roadmap tracks the remaining store work under [reactive stores](../../design/release-plan.md), including projections, finer field tracking and broader ownership analysis.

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
first slice, and remain default-profile-only. Indexed nested list paths,
general property subscriptions and async/action/collection draft profiles
remain unsupported.
