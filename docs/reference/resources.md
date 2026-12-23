---
title: "Resource contracts / Gandr"
description: "Declare consuming native adapter operations and close unused handles."
eyebrow: "SERVER REFERENCE"
---

# Resource contracts

A native adapter can declare that an operation consumes a handle. Gandr checks
the handle's identity through local aliases, rejects a second consume and closes
an unused handle when synchronous page initialization finishes.

## Declare the adapter contract

This example uses an in-memory adapter. Its `read` operation consumes the open
body and returns an integer. The adapter remains ordinary Goose; the contract
gives the GSX compiler its ownership rules.

<!-- gandr:example {"ref":"ExampleResourceContractsPlayer"} -->

**`examples/resources/ResponseBody.gsx`**

```gsx
import body_adapter from "./body_adapter";

resource ResponseBody {
    issuer body_adapter::open() -> ResponseBody;
    inspect body_adapter::is_open(ResponseBody) -> bool;
    consume body_adapter::read(ResponseBody) -> i64;
    cleanup body_adapter::close(ResponseBody) -> bool;
}

fn App() {
    let body = body_adapter::open();
    let is_open = body_adapter::is_open(body);
    let value = body_adapter::read(body);
    return <>
        <p>Body open: {is_open}</p>
        <p>Body value: {value}</p>
    </>;
}
```

**`examples/resources/body_adapter.goose`**

```goose
// In-memory adapter used to demonstrate a consuming operation.
namespace body_adapter;
import std;
var opened: bool = false;
fn open() -> i64 { assert(!opened); opened = true; return 1; }
fn is_open(handle: i64) -> bool { assert(handle == 1); return opened; }
fn read(handle: i64) -> i64 {
    assert(opened && handle == 1);
    opened = false;
    return 42;
}
fn close(handle: i64) -> bool {
    assert(opened && handle == 1);
    opened = false;
    return true;
}
```

<!-- /gandr:example -->

`issuer` identifies the zero-argument acquisition. `consume` takes that nominal
resource and transfers responsibility to the adapter operation. cleanup
returns a boolean indicating whether an unused handle closed successfully.
The adapter must honor those declarations; Gandr cannot inspect an external
library's resource behavior.

## Non-consuming inspection

`inspect` receives the same nominal handle but does not consume it. The example
renders the boolean `is_open` result before `consume` reads the existing value
`42`; the adapter still owns the handle until consumption or cleanup. Inspection
does not provide authentication, network validation or a browser resource
boundary.

The consume/cleanup operation is selected by the nominal handle argument, not
by the order of resource declarations. The checked fixture
`tests/fixtures/resource-contract/SharedFirst.gsx` uses one ordinary
`shared::read(i64)` adapter operation for both `FirstBody` and `SecondBody`;
`SharedSecond.gsx` reverses the declarations, and both orders execute with the
same nominal results. Goose also permits a zero-argument issuer overload beside
the one-argument consume overload. Reusing one exact operation call for both
consume and cleanup is rejected as an ambiguous role.

An alias such as `let other = body;` refers to the same resource. Consuming both
names is a compile error. Resource handles cannot enter signals, component
props, markup or asynchronous work. The returned ordinary integer can be
rendered normally.

## Native initialization and failures

Compile the component with `gsxc examples/resources/ResponseBody.gsx --root App`.
Relative adapter imports are resolved from the authored file and included in
build dependencies. No support-file copy or browser import is required.

The generated native host initializes the page, closing unconsumed resources
in reverse acquisition order. Consumed handles are not closed a second time.
Handles live outside resumable application state. These pages have no browser
activation module or serialized resource state.

A cleanup failure produces an HTTP 500 through the native host. A failing
selected prerender aborts publication and retains the last successfully built
static output. Ordinary checking and building do not execute the adapter until
a route is rendered or explicitly [selected for prerendering](../learn/building/rendering.md#choose-static-routes).

## Current scope

Contracts support synchronous native initialization, zero-argument acquisition,
an integer or boolean consume result and boolean cleanup. A page may acquire each contract
once, with at most eight acquired contracts. Analysis tracks up to sixteen
bindings per nominal contract; aliases share the same consumed identity. An
unused declaration acquires nothing. Pages that acquire resources cannot also contain interactive state,
effects, async work or dynamic/keyed children.

Borrowing, transfer between owners, resource-returning async functions,
asynchronous cleanup and general exclusive-resource analysis remain outside
this profile. A resource contract does not add authentication or transaction
rollback behavior.
