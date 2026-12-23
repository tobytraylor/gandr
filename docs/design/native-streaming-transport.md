# Incremental native responses

December15,2026. B235 extends the libuv capability layer in
`src/server/transport.c`; application scheduling and component semantics stay in
Goose. The response path supports HTTP/1.1 GET responses independently of the
existing complete-response functions.

```goose
extern fn r_stream_begin(id:i64,status:i32,mime:i32) -> i32;
extern fn r_stream_write(id:i64,body:const u8[:]) -> i32;
extern fn r_stream_end(id:i64) -> i32;
extern fn r_stream_abort(id:i64) -> bool;
```

Begin currently accepts status200 and plain-text/HTML MIME0/1. It writes the
headers with chunked transfer encoding and no-store, retaining pending timers
and I/O. There is no Content-Length and no compression in this slice. RPC/auth
responses and HTTP/1.0 are deliberately excluded from this path. Existing
one-shot responses retain their framing and behavior.

Begin/write/end return1 for accepted,0 only when this connection has a write
still in flight, and-1 for invalid state/input or capacity failure. Each accepted
write copies its bytes before returning; no Goose pointer survives the call.
Only one write is admitted at a time, at most16KiB of body plus framing, charged
against the existing16MiB global output budget. A rejected busy write consumes
no bytes. Global allocation/admission failure is an error rather than a wait
whose wakeup cannot be guaranteed.

Transport event kind5 is a drain wakeup carrying the connection's monotonic ID.
The Goose caller retries its retained next packet, then continues pulling output
only as capacity permits. Event kind2 remains task completion; kind3 remains
disconnect. End also waits for the previous write, then sends the terminal chunk,
retires remaining tasks and closes after flushing. The absolute request deadline
continues running. Failure/deadline after headers closes an incomplete response;
it cannot send a second status line or pretend a partial body completed.

The focused fixture uses a real timer to send a shell before its delayed result.
`python3 tests/stream_transport.py` checks early wire bytes with pending work,
later chunk/final framing, disconnect cleanup, bounded slow-reader output and
ordinary response coexistence. Its mixed-load section additionally keeps one
slow reader parked while a second `/bulk` producer is drained, completes eight
short `/plain` requests, and verifies bounded output, cleanup and subsequent
admission. This is functional progress evidence, not a round-robin, latency or
slot-reuse claim. `--sanitize` runs the same fixture with native
ASan/UBSan instrumentation. These checks are transport evidence, not a precision
benchmark or proof of general compiler-generated SSR.

Leptos's [SSR modes](https://book.leptos.dev/ssr/23_ssr_modes.html) inform the
engineering boundary: out-of-order HTML needs browser patch placement, and
server-started data should not be fetched again merely to activate the browser.
Gandr must generate typed component output and supply an explicit completed-state
handoff before claiming those full semantics. This transport does not transfer
native sockets or pending continuations into browser linear memory.
