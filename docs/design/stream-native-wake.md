# Internal native stream wake adapter

`packages/runtime/streams/native_wake/stream_native_wake.goose` is an internal bridge for a native
host that already owns a libuv loop. It does not change the stream authoring API
or make the stream runtime depend on HTTP transport.

The C companion uses bounded generation-tagged timer slots. A libuv callback only
places `{owner, generation, monotonic_time}` in a bounded queue; it never calls
Goose reentrantly. Goose drains that queue, rejects stale generations, converts
the host monotonic time to the scope's virtual clock origin, calls
`streams::advance`, and rearms the next `streams::deadline`.

The focused proof uses a standalone default libuv loop and checks real timer
delivery, generation cancellation, bounded dispatch and disposal. It is not a
claim that the production HTTP server is wired to stream scopes; that remains a
separate host integration step.

Queue overflow is a sticky adapter fault: the C counter saturates rather than
wrapping, and the host must explicitly fail or resynchronize affected scopes.
Closing the adapter clears active timer handles and the queued events, but does
not silently recover a lost wake; reattachment does not clear the cumulative fault counter. The embedding host
must explicitly handle that fault rather than assuming reattachment recovers it.


Scope disposal and native cancellation are explicit host responsibilities: pair
`streams::dispose` with the adapter's cancellation before retiring its wake.
The native bridge is not automatically attached by the current HTTP server.
The tests own and close their libuv loops; the package only manages its timer
handles on the loop supplied by an embedding host.

Focused evidence includes native C and real Goose-package interop under
ASan/UBSan, timer-slot churn, queued cancellation, two-owner isolation,
64-timer/128-event capacity, generation limits and actual `uv_loop_close`.
Sanitizer execution follows the contributor harness with LeakSanitizer disabled;
it is not a general leak-freedom or production-host claim.

## Gate for HTTP-host integration

The native transport already owns and services a libuv loop, but an HTTP
connection is not currently a `streams::Scope`. The existing HTML output
stream uses the output runtime rather than this event-stream library. Attaching
the adapter to the loop alone would therefore have no application consumer.

Before automatic attachment, B047 needs a concrete generated consumer and an
explicit host-owned association between that consumer's scope and its wake.
The host must wake its Goose dispatcher when a timer queues an event, drain the
matching scope, and cancel the wake when the request disconnects or its owner
is disposed. Admission and output backpressure must remain bounded. A focused
HTTP test must cover disconnects, unrelated concurrent owners, stale wakes and
loop shutdown before this can be described as production-host integration.

This is an implementation prerequisite, not a new subscription API or a second
implicit lifecycle for HTTP connections. The current explicit adapter remains
usable by hosts that already own their scope and loop.
