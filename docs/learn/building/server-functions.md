---
title: "Server functions / Gandr"
description: "Call a server implementation through one typed authoring model."
eyebrow: "BUILDING APPS"
---

# Server functions

Call a server implementation through one typed authoring model.

## Declare server-only work
For reactive reads, server async fn declarations in the server input become public generated functions. Explicit writes use the separate [server-action profile](server-actions.md). Private helpers and native capabilities stay out of the browser build. Shared code can compose these functions through ordinary async calls.

The declaration controls the boundary: `server async fn` exposes a server read,
while `extern async fn` declares a private operation supplied by a native
adapter. An ordinary [`async fn`](../../reference/async.md) can compose calls in shared code; [`async`](../../reference/async.md) alone
does not select the server. For saving data from an event, use `server action fn`.
See [the declaration comparison](../../reference/actions.md#choose-the-declaration)
for the call paths and the synchronous `extern fn` capability form.

## Native and browser calls
During native SSR the implementation is called in process. Browser Wasm calls a generated typed POST reference. Arguments and results use generated strict codecs; zero-argument functions require an empty body. Function identities and build schemas protect against incompatible signatures.

## Supported values
Defined calls accept integer, boolean, bounded UTF-8 string, or supported
flat-record arguments. The declaration determines the argument count, and
generated requests have bounded storage. Results may be an integer, boolean,
bounded UTF-8 string, or flat shared record. See the
[server boundary reference](../../reference/server-boundaries.md) for the
admitted shapes and host limits.

## Validate and authorize on the server

- Validate application rules after decoding, even when the argument type matches.
- Authorize access using the server's [request context](../../reference/request-context.md)
  where the host supports it. Treat any account ID passed by the browser as input.
- Keep credentials and private helpers in the server input or native support module.

## Pass a typed record

<!-- gandr:example {"ref":"ExampleServerRecordParametersPlayer"} -->

**`RecordParametersComponent.gsx`**

```gsx
fn App() {
    signal id = 17;
    signal result = loadProfile(id);
    return <p>{result}</p>;
}
```


**`RecordParameters.gsx`**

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


**`RecordParametersServer.gsx`**

```gsx
// Server-only source for RecordParameters.gsx.
server async fn getProfile(profile: Profile) -> i64 {
    return profile.id;
}
```
<!-- /gandr:example -->

The shared file declares Profile and constructs its id, enabled and label fields.
The server-only file accepts Profile directly. Generated browser code serializes
the fields in schema order; the server decoder validates them and constructs an
owned record before invoking the implementation. The component reads the result
through an ordinary async signal.

This source is checked through a controlled request round trip: the generated
browser task emits its request, the generated registry decodes it, the native task
executes getProfile, and the result completes the original caller. The same proof
runs natively and in Wasm. It is not a live HTTP preview or a production transport
claim. Records have at most eight integer, boolean or bounded UTF-8 fields; each
text value is bounded to 256 bytes and the current framed request body to 384 bytes.

## Try the real path
The [server-function example](../../../examples/server_functions/Server.gsx) uses a controlled HTTP lookup, not a database. [Owned record results](../../../examples/async_records/Component.gsx) extend the same bridge. General authentication/context, production transport policy, database integration and general mutation/revalidation APIs are outside this profile. The first [explicit form action](../../../examples/actions/Component.gsx) demonstrates a bounded process-memory backend write.

## Loading, failure and visible order

Server calls now use the existing Loading/Errored/Reveal contracts, including
retained refresh, scoped retry and completed safe-error resumption. Read
[Full-stack async UI](full-stack-boundaries.md), the
[Reference](../../reference/server-boundaries.md), and run the
[dashboard sample](../../../examples/apps/dashboard/README.md) with its complete source and native host.


## Fieldless enum arguments and results

Imported Goose fieldless enums are supported in the bounded server-function
profile. Use the same declaration in the component, shared async functions and
server implementation. The generated decoder rejects undeclared numeric values;
ordered member names and values contribute to the endpoint identity.

<!-- gandr:example {"ref":"ExampleServerEnumsPlayer"} -->

**`Component.gsx`**

```gsx
import messages from "./messages";

fn App() {
    signal input = messages::Locale.en;
    signal locale = loadLocale(input);
    return
    <p>{locale}</p>
    ;
}
```


**`Functions.gsx`**

```gsx
import messages from "./messages";

async fn loadLocale(locale: messages::Locale) -> messages::Locale {
    return getLocale(locale);
}
```


**`Server.gsx`**

```gsx
import messages from "./messages";

server async fn getLocale(locale: messages::Locale) -> messages::Locale {
    return locale;
}
```


**`messages.goose`**

```goose
namespace messages;

enum Locale { en, fr, es }
```
<!-- /gandr:example -->

The four files above are the real focused native/Wasm fixture. This is a
code-only example rather than a running RPC preview. Nested and collection
codecs remain outside this increment.
