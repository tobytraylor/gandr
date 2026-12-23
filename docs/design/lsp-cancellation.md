# Native LSP cancellation

The compiler LSP keeps one semantic worker active at a time. While that worker
runs, the native transport reads only bounded Content-Length frames; JSON-RPC
interpretation remains in Goose. A matching `$/cancelRequest` is handled by the
Goose loop, which returns JSON-RPC `-32800`, kills and waits for the worker, and
discards partial worker output. Unrelated complete frames are deferred in a
bounded FIFO and replayed in arrival order after the active request ends.

The transport does not scan JSON, run a second protocol model, or add a
production delay hook. Partial frames remain in the native byte buffer until a
complete frame is available. Oversized or malformed framing fails closed, and
the existing worker timeout/kill path remains in force. Cancellation is
request-ID exact; an unknown cancellation does not abort active work.

The focused proof is `tests/lsp_cancellation.py`. It sends active and queued
requests in one stdio write, cancels queued semantic or formatting requests
before they start, checks exact cancellation errors, deferred hover handling,
Unicode IDs including a 600-byte queued ID, numeric-versus-string ID
non-matches, missing/null/object ID non-cancellation, formatting recovery,
formatter/hover coexistence, ID reuse and fatal deferred-queue overflow. The
subprocess tool may be selected with `GANDR_LSP_TEST_TOOL` for installed-SDK
checks.

Queued cancellation uses bounded Goose metadata kept parallel to the native
frame FIFO. The native layer exposes only whether a read came from that FIFO;
it does not parse JSON. Metadata is recorded only for valid JSON-RPC 2.0
semantic/formatting requests with integer or string IDs, retaining the full ID
up to the existing frame limit. A queued request marked canceled is answered
with `-32800` without starting a worker, while later non-canceled requests
retain FIFO order. Cancellation received before a request enters the FIFO is
not remembered, so later reuse of that ID is unaffected.

## Reuse review

December20 review consulted [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index), then inspected the
existing cached `goose-process` source snapshot recorded at
`4cf1f13302ad5b42f3ca94f3c7a829c44b7ee60e` under
`build/research/community-migrations`. Its `run`, `start(args, options, child)`,
`step` and `io_step` APIs supervise executable children; they do not expose
forking the current compiler with its parsed state. The snapshot describes an
experimental Apache-2.0 API requiring Linux 5.3+/glibc 2.34+; compatibility with
the current compiler would need separate qualification. Remote source access
was unavailable during this recheck, so this is a cached-source assessment.

Retain the current compiler fork and small native I/O capability for this
increment, with JSON and request ownership in Goose. Replacing the compiler
worker with executable spawning would change its reuse model. Generic
executable-process reuse remains the separate B302 review; no third-party
source or new consumer dependency was introduced here.
