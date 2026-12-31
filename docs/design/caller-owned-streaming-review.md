# Caller-owned streaming and transport ownership — December30

Toby authorized a bounded experiment after the function-color/event-loop
review. These probes did not change the production runtime or transport.
Subsequent explicit contexts, Goose HTTP policy and independent Goose-owned
identity loops are documented separately in transport-contexts.md.
Later B362 production work now qualifies immediate libuv gathered writes with
an owned unsent-suffix fallback; see roadmap/B362.md and the current transport
contract. It does not adopt caller-owned coroutines or asynchronous Goose
borrows. The socketpair/coroutine evidence below remains historical research.
Research sources, two native proofs and hashes are retained outside this
repository at /home/toby/dev/gandr-research/caller-owned-streaming/,
with qualification.json and per-probe reproduction instructions.

## Goose features exercised

The pinned native Goose v2026.6 accepts an experimental coro fn that borrows a
caller-owned growable Workspace. Its frame stores a workspace reference, chunk
size, fixed offsets/size and suspension tag; no body buffer is copied into the
frame. Two live frames resume alternately, zero acknowledgements repeat the
range, and partial acknowledgements advance only by the accepted prefix.
Stopping resume is caller control, not a general structured cancellation API.

The separate native Goose/C proof uses two Unix socketpairs and 262,144-byte
payloads. C synchronously sends a borrowed slice and retains no pointer after
return; Goose retains/retries the unsent suffix. Both contexts explicitly
observe positive short writes and would-block, drain in 4KiB steps, match
received byte counts/FNV checksums and close. This is serial, one-thread context
isolation, not a multicore or libuv integration test. A slice is passed with its
actual by-value pointer/length FFI shape; no ad-hoc flattened ABI is assumed.

Current Goose stacks are compiler-assigned lifetime storage, not movable Stack
objects. Growable locals cannot cross yield; references must lead outside the
frame. A compression pipeline can instead use a longer-lived owner for input,
workspace and output, passing ready spans through stages. Ordinary growable
function results build directly in the caller's destination, which avoids a
separate return-value copy but does not grant coroutine stack transfer.

## What the transport owns

packages/server/transport.c is Gandr's networking adapter. The earlier static s
has since been replaced by explicit contexts owning each libuv loop/listener,
connection table, event queue and accounting. Connections have separate Conn
state/buffers inside their owner. Actual Goose workers can now run independent
identity or opt-in Brotli contexts; gzip/DB/auth still have an exclusive lease.
Goose workers' separate globals do not duplicate remaining C provider statics.
Full-feature multicore serving still needs provider isolation/data-sharing
decisions, codec budgeting and an application/ingress launcher.

Picohttpparser is a stateless buffer parser; it does not impose a server singleton.
Libuv supports multiple loop instances on separate threads, with thread-affine
handles. Its work pool is separately process-global (the DB/auth workers use
uv_queue_work); that is a distinct capacity/tuning question, not evidence of a
measured limit. References:
https://github.com/h2o/picohttpparser and
https://docs.libuv.org/en/v1.x/design.html and
https://docs.libuv.org/en/v1.x/threadpool.html.

The gzip adapter has a shared eight-slot Goose module and one scratch buffer;
Brotli encoder state is per stream; loader references and budgets have since
been moved into each transport owner.
These are ownership/refactor seams, not proof that either codec library must
be replaced. B357 records the user's willingness to replace a C dependency if
actual synchronization/copy/scaling evidence warrants it. Remove a Gandr adapter
constraint before attributing it to a third-party algorithm.

## Copy boundary and next proposed experiment

The current uv_write path copies body/framing into retained C-owned storage.
Libuv requires stable buffers until completion; it does not inherently require
a copy. Goose currently prohibits retaining an FFI borrow after the call, so
stable addresses alone do not authorize passing a Goose slice to uv_write and
returning. The retained copied path remains correct under today's contract.

A uv_try_write attempt can borrow only for the immediate synchronous call; on a
short write/EAGAIN, the owner retains its suffix until a writable wake. The
socketpair probe supports that lifetime idea but uses send, not uv_try_write.
The next proposed test is a real libuv loop, caller-owned coroutine, readiness
wake, fairness budget and cancellation together. No production adoption,
throughput improvement, lower RSS, Wasm support, TLS/compression/HTTP framing,
or physical stack ownership transfer is established by these two proofs.
Serialization/escaping/compression still transform bytes and kernel copying
remains. Borrowed scatter/gather can avoid redundant user-space staging while
preserving last-use, progress credits and backpressure (B020/B362).
