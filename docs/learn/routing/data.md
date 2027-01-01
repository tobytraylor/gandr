---
title: "Data loading and mutations / Gandr"
description: "Load data from reactive inputs, submit explicit server writes, and choose how results appear."
eyebrow: "ROUTING"
---

# Data loading and mutations

Load data when a page needs it. Save changes when the user submits. Gandr
supports these in distinct profiles, with separate runnable examples for a
reactive score lookup and a preferences form.

## Load data from a reactive input

Read the three files in order. The component calls `loadProfile(id)` and
uses its eventual result as a signal. `loadProfile` lives in the shared
file, where it wraps the ID in a `Profile` record. The actual server call is
`getProfile(profile)`.

**RecordParametersComponent.gsx**

<!-- gandr:example {"ref":"DocRouteReadComponent"} -->
```gsx
fn App() {
    signal id = 17;
    signal result = loadProfile(id);
    return <p>{result}</p>;
}
```
<!-- /gandr:example -->

**RecordParameters.gsx** (shared)

<!-- gandr:example {"ref":"DocRouteReadShared"} -->
```gsx
// Shared/component source: the server declaration lives in
// RecordParametersServer.gsx and is excluded from browser Wasm.
struct Profile {
    id: i64,
    enabled: bool,
    label: string
}

async fn loadProfile(id: i64) -> i64 {
    let profile = Profile {
        id: id,
        enabled: true,
        label: "standard"
    };
    return getProfile(profile);
}
```
<!-- /gandr:example -->

The server input declares what runs when `getProfile(profile)` is called.
This example returns the ID so you can see that it survived the round trip.
During server rendering, the call runs in process. In the browser, generated
code calls the server endpoint.

**RecordParametersServer.gsx**

<!-- gandr:example {"ref":"DocRouteReadServer"} -->
```gsx
// Server-only source for RecordParameters.gsx.
server async fn getProfile(profile: Profile) -> i64 {
    return profile.id;
}
```
<!-- /gandr:example -->

See the [complete record-argument example](/learn/examples/server-record-parameters)
for the shared type and function. In the interactive
[score example](/learn/examples/server-functions), click **Next input** to
replace the input to two reads and see the total update once both are ready.
[Server functions](../building/server-functions.md)

Independent async reads can start together. A call that needs another
result starts when that argument is ready. Use the
[Loading, Errored and Reveal guide](../concepts/boundaries.md) to choose how a
supported profile handles a first load, failure, or sibling visibility.

For a filter or page number in the URL, decode the owning route's query fields
before starting dependent work. A missing key can use its struct default.
Handle invalid and duplicate input explicitly so a bad URL cannot silently
trigger a read for the wrong value. [Typed URL query values](../building/url-query.md)

## Choose what the first response sends

A matched native/Wasm profile can serialize a completed owner view and resume
it without refetching on load. The separate
[streaming profile](../building/streaming.md) can send ready HTML and later
fill slots. Choose the host and capabilities used by the example you follow.
[Rendering modes](../building/rendering.md)

## Submit a server write

The preferences form invokes the write explicitly with
`onSubmit={() => response = savePreferences(name, plan, contact)}`.
The native backend validates and saves the draft, then returns a revision.

<!-- gandr:example {"ref":"DocRouteWriteServer"} -->
```gsx
// Public action declaration; the native capability stays in Backend.goose.
extern fn persistPreferences(name: string, plan: string, contact: string) -> i64;

server action fn savePreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
```
<!-- /gandr:example -->

Open the [server actions example](/learn/examples/server-actions), edit a
preference, then select **Save on server**. The fieldset disables while the
write is in flight. The last confirmed revision stays visible until the server
returns its replacement. See the [complete form and backend](../building/server-actions.md).

Validate writes on the server. A cancelled browser call can discard its late
result while a write already committed on the server still takes effect.
The [action reference](../../reference/actions.md) covers
pending state, duplicate submissions, and failure behavior.

## Refresh the data that changed

In supported async-view components, an event can call
[`refresh(result)`](../../reference/async.md#async-signal-refresh) to rerun a
read without changing its input. In the preferences example, the action
returns a revision and publishes it directly. That form uses a separate
profile. A router-wide data cache, deduplication across routes, data preloads
on link intent, and automatic post-mutation revalidation remain planned.
[Routing roadmap](/roadmap#B017)

## Protected routes and request boundaries

Authorize sensitive reads and writes on the server in the selected host.
Check the [request-context contract](../../reference/request-context.md) for
what that host exposes and which values can cross into browser code.
