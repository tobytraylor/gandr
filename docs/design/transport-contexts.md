# Native transport contexts — December30

B366 first increment is implemented in packages/server/transport.c. The transport
state is an explicit C-owned GandrTransport: one loop/listener, connection and
operation slots, event queue, counters, capacities and output accounting.
Conn/Op and libuv handles carry their owner; callbacks derive that owner rather
than reading an ambient binding. A thread-local pointer is only the compatibility
binding for the existing r_* Goose ABI, not the transport state itself.

## Lifetime and integration

The native host API is declared in packages/server/native/transport_context.h:
create with feature flags, bind on the creating thread, start through r_start,
process events through http_policy::next(), stop, drain until it returns 0,
finish and destroy. Raw r_next is the private native event pump.
A context cannot bind to another thread or be destroyed with live loop/operation
storage. Binding can temporarily switch between explicit same-thread contexts;
a caller must keep their owners alive and pump them. An implicit legacy context
must finish before switching away, because its storage has no external owner.
Callbacks cannot change bindings while that loop is being polled.

The existing Goose r_start/request/reply APIs remain available: r_start
creates and binds an implicit full-feature context, and r_finish frees it after
shutdown drains. Request IDs remain process-wide unique and monotonically
increase; an atomic reservation fits a context's independently selected free
slot, avoiding collisions or making local capacity depend on other workers'
slot usage. Cross-context IDs fail lookup. Cancellation, deadlines, completion
queues, output bounds and retained-copy writes keep their existing semantics.

The header is in native-files.txt so ordinary application staging, cache keys
and SDK packaging include it. No SDK package was rebuilt/published here.

## Shared providers remain deliberately constrained

features=0 creates an independent identity-encoding transport. R_CONTEXT_BROTLI
adds independent Brotli encoding. The default R_CONTEXT_SHARED_PROVIDERS flag
still reserves an exclusive process lease for gzip and optional auth/SQLite.
A second started
context requesting those providers fails with UV_EBUSY before activating them.
This is an ownership guard, not a throughput measurement or parallel codec claim.
An identity context respects encoding negotiation; it cannot promise an encoding
that it does not provide.

DB/auth bind APIs now accept a loop, wake callback and owning context, reject
rebinds, capture wake/context in each submitted job and check the owner on
provider access. Release refuses pending/unconsumed jobs. DB scope close keeps
its external binding for a later scope on the same live reactor; final context
release detaches it. No Goose slice is retained by these bindings.

SQLite still has one in-memory database; a new context must not silently create
a different application database. Gzip's separate Goose image remains shared
behind the lease. Brotli loader references and budgets are now per owner.
Separating the remaining provider owners,
choosing database sharing, configuring ingress and launching Goose application
workers are later work. The normal website/server still uses one worker. Each
context's byte/admission limits are local; a future launcher must budget their
sum deliberately. No same-port sharding, TLS, scheduler migration, live graph
stealing or multicore performance result is supplied by this increment.

## Focused checks

- npm test -- --transport-contexts-only: two real native C owner threads on 5587/
  5588, foreign-ID and cross-thread binding rejection, live-destroy rejection,
  independent shutdown/sibling progress, shared-provider lease conflict/reuse.
  This tests the transport substrate, not a Goose-worker application launcher.
- tests/stream_transport.py: existing real-socket gzip/br/deflate negotiation and
  round trips, initial/late chunks, drain/disconnect and bounded admission.
- extensions/db/tests/reactor/SharedLoop.goose: explicit binding, captured wake,
  conflicting bind/busy-release rejection, cancellation and shutdown.
- extensions/auth/tests/email/Conformance.goose: existing native provider checks.

Logs/binaries: build/transport-contexts/. C syntax checks and focused test source
format checks pass. The local 5575 site retains its prior prepared build because
server-library edits require prerequisite preparation; its health check passes.
No full website/SDK rebuild, full suite, benchmark, commit or publication ran.

## Goose HTTP policy increment

Protected RPC/auth request policy now lives in
packages/server/native/http_policy.goose. The module checks marker headers,
loopback Host/Origin agreement, content type, fetch-site policy and duplicate
sensitive headers. Existing status codes and route-specific behavior are
preserved, including auth GET behavior. All first-party native Goose hosts use
http_policy::next(); the native file manifest stages the module with the host.
The CLI rewrites the filesystem-site host import to framework/native; the
single-app host already lives inside framework and uses ./native directly.

C still owns pico/framing validation, method/body limits, connection deadlines,
response construction, encoding negotiation and retained asynchronous buffers.
When protected headers are complete, C queues private event6 and returns from
the event pump. Goose copies the bounded header once, checks it using spans and
SDK byte search, then accepts or rejects it. Acceptance with an incomplete body
resumes pumping; only a complete admitted request becomes application event1.
Invalid headers can be rejected before waiting for a body. Closed/expired
request identities fail the handoff. No C callback reenters Goose, borrowed
header escapes or second Goose runtime is introduced.

Focused evidence is under build/http-policy/: focused.log covers the pure
policy cases and real-socket streaming/compression regression, including early
rejection and withholding a valid partial body from handlers. The reused RPC
fixture's browser-run.log covers real typed HTTP requests, supersession and
disposal in Chromium/Firefox; its existing generated model and Wasm were reused
and only the native host was rebuilt. context-regression.log confirms independent
context behavior still passes. checks.json records the changed-source hashes.
consumer-site-build.log records a one-route CLI build using process compiler
mode, including the actual staged policy import and successful native link.
These HTTP-policy checks do not qualify provider parallelism or a new deployment. The local
website still retains its previous prepared snapshot; no broad prerequisite or
website rebuild was needed for this increment.

## Goose-owned loop entry

packages/server/native/owner_loop.goose supplies the internal lifecycle entry
for a Goose thread_fn: start(Options), next(), stop(), then continue next()
until0 and finish(). Options select the listener port, connection capacity,
request-deadline duration and auxiliary admission limit. Startup creates
an identity context, optionally with Brotli, on that worker's native thread; invalid startup cleans
up and a second start cannot replace its live context. The pointer-free C entry
never exports a native context pointer into Goose. Existing default hosts still
use their single full-feature context.

Workspace is a noncopyable Goose root with caller-owned event/response buffers.
Keep it outside individual handlers and clear/reuse the fields. The current
reply path copies retained bytes before returning; this makes response-buffer
reuse valid without claiming borrowed asynchronous socket output. Request task
scopes/stores and completion routing stay local to the worker. Task owner IDs
are local to a Goose program; cross-worker messages must carry the destination
owner/request authority rather than assuming a task token is process-global.

`npm test -- --owner-loops-only` runs two actual Goose worker programs on5587/
5588. It checks invalid/duplicate startup, canonical typed task completion,
local counters, one-job-per-owner auxiliary admission, timer and sibling
progress, disconnect/late-result suppression, caller-owned workspace use and
shutdown/draining while auxiliary work is outstanding. The auxiliary operation
is the existing simulated blocking driver, not a new general offload API.
Each owner has its own limit; an eventual launcher must budget their sum and
account for libuv's shared worker pool. Logs/hashes are in build/owner-loops/.

This is a reusable lifecycle primitive and integration proof, not same-port
ingress, round-robin connection distribution, general provider parallelism, throughput
measurement or production crash recovery. Normal worker exit explicitly drains
and finishes native resources. Goose contained-worker aborts alone would not
clean C-owned loops, so do not use contained worker restart as a recovery policy
without an additional native cleanup design.

## Per-owner Brotli increment

Options.brotli opts an independent Goose owner into R_CONTEXT_BROTLI without
acquiring the gzip/auth/SQLite lease. Each transport contains its own codec owner:
dynamic-loader references, function table, live encoder count and memory budget.
Encoder allocator callbacks carry that owner explicitly. Existing defaults are
16MiB per owner,2MiB per encoder and64 live encoders per owner; a future launcher
must budget their aggregate. No process-wide16MiB cap is claimed. Existing
full-feature single-owner behavior and encoding preferences are preserved;
Brotli-only owners cannot promise gzip/deflate or attach DB/auth.

Release refuses live encoder/allocation state. Closing or stopping one owner
releases its streams and loader references without invalidating a sibling.
There is no shared mutable Brotli counter/loader table or hot-path ownership
lock in this adapter. The OS loader may internally synchronize cold dlopen calls.
Buffers retained by native writes are still copied C-owned buffers.

The owner_loops proof now checks two retained Brotli streams, real round trips
from both owners, independent budget return, sibling survival after shutdown
and the prior task/workspace checks. A small native companion checks budget/slot
rejection, refusal to unload a live encoder and sibling encoding after the first
owner's release. Existing gzip/br/deflate socket/streaming checks also pass. Logs:
build/owner-loops/brotli-run.log and brotli-stream-regression.log; the earlier
identity proof is retained under before-brotli/. No throughput benchmark or
multicore application launcher is claimed. Next proposed step: gzip image/
workspace ownership, then explicit database/auth sharing semantics.

The later clean website build and local watch refresh include these validated
transport changes. The normal producer/compiler watcher is serving on5575;
see website-build-timing.md and build/site-clean-20261231T021308Z-retry3/.
The clean timing predates the Brotli increment; its tests, dev refresh and live
preview checks are separate. No remote deployment or Git publication occurred.

## Goose-owned complete-response gzip

The optional package `packages/server/native/gzip_response` calls the existing
goose-compress library directly inside the owning Goose worker. Construct its
noncopyable `Workspace` once outside the request loop, pass it by reference to
`gzip_response::reply`, and reuse it. The encoder resets in place between
responses; the output buffer retains capacity. Under Goose's package rules the
root program must also declare the existing goose-compress package import; see
`tests/transport_contexts/goose_gzip_owners.goose` for the complete working entry.
Identity-only programs need not import this optional package.

`r_response_encoding(id,status,mime,raw_len,supported)` validates live request
authority, status/MIME, decoded bounds and Accept-Encoding policy. It returns
identity, gzip, no acceptable representation or invalid metadata. Support1 means
gzip only, without implying deflate. `r_reply_encoded` rechecks coding and length
bounds, then shares the response submission/cleanup path. C consumes writable
bytes immediately and owns a copy of any unsent suffix before returning, so the
Goose output buffer can be cleared immediately. No Goose reference crosses an
asynchronous write lifetime.

This path works on independent owner loops without the shared gzip image or its
provider lease. The older exported gzip module remains leased for existing
default/streaming callers; auth/SQLite sharing is also unchanged. Encoding is
synchronous and complete-response only. It does not supply streaming encoder
banks, yielding, compressed caches, borrowed socket output or an application
worker launcher. Per-worker workspace/output limits still need aggregate
budgeting before such a launcher is enabled.

`npm test -- --owner-gzip-only` builds and runs two actual Goose worker threads
on5587/5588: repeated gzip round trips, identity fallback and exclusion,
incompressible output, empty identity output, invalid metadata without request
mutation, and independent shutdown/sibling progress. Evidence and exact source
hashes are in `build/owner-gzip/checks.json`. The existing
`tests/stream_transport.py` regression also passes after response submission was
shared, including gzip/br/deflate, retained writes, drain/disconnect and bounded
admission. Its log is
`build/website-efficiency/gzip-legacy-stream-regression.log`. These functional
checks establish ownership and response behavior, without a throughput,
lower-memory or static FTLC parity claim.

## Cached prerendered representations

B114 now adds stored identity/gzip delivery to the canonical filesystem-site
host. Explicit prerender/export produces `.gz` sidecars and representation
hashes; startup validates them against the compiled policy/renderer and retains
bounded immutable payloads. The `r_reply_cached_html` entry negotiates stored
representations, emits ETags/Vary and handles conditional GET304 without opening
a codec. It submits spans through the same immediate-write/owned-suffix path,
so this is compatible with retained native writes. The focused proof
serves exact cached gzip even with the legacy gzip module unavailable, checks
corruption/source-edit invalidation and leaves unselected routes live. See
roadmap/B114.md and build/precompressed-responses/checks.json. Component and
compressed-fragment reuse remain pending.

B370's first increment separately reuses the single-root host's program-owned
SSR response buffer between sequential requests. It is cleared before building
the next document, after the native reply consumed bytes or copied its suffix. The
integrated root/404/root proof passes on5587; evidence is under
build/b370-workspaces/. This is deliberate code-level reuse, not dynamic
capacity tuning or a measured allocator/throughput gain.

## Sequential HTTP/1.1 reuse

B369 now rearms admitted complete HTTP/1.1 responses after the final write
callback. The old request's end event remains observable, old task/reply
authority is rejected, and the new ID preserves the physical connection's slot.
Output storage/accounting, parser/body/policy state and encoding preferences are
reset before new input. The existing10s idle timer replaces the completed
request deadline; new input restarts the configured request deadline. Explicit
close, HTTP/1.0, rejected requests and streaming retain close behavior. No
concurrent pipelined handlers or live graph transfer is introduced. See
roadmap/B369.md and build/b369-keepalive/checks.json for the isolated Slipstream
proposal, integration corrections and focused socket/stream/cache evidence.

## Immediate gathered writes and owned suffixes

B362 now tries one `uv_try_write` over at most three spans before allocating
retained output: header/body for complete responses, prefix/body/suffix for
stream chunks. The syscall consumes the immediately writable prefix while all
borrowed spans remain valid. Only the unsent suffix is copied and passed to
asynchronous `uv_write`. Full sends retain no payload buffer; `output_bytes`
accounts zero for that path and only the copied remainder for partial sends.
Full-size budget admission still precedes the attempt so fallback space is
available. Unexpected write errors close the connection.

Immediate completion remains deferred until `r_next`: a context-local intrusive
queue pins each connection, without retaining spans, and dispatches its ordinary
C callback outside the Goose handler. Stream busy/drain behavior and keep-alive
cleanup therefore retain their asynchronous ordering. The loop never blocks
with these completions pending; stop/close drains pins and finish rejects a
pending queue. Existing per-connection write guards and64-event poll budget
remain in force.

`r_stats` now separates immediate bytes, copied bytes and full/partial/blocked
attempts. The actual TCP proof uses test-only small socket send buffers,
observes full and partial writes, overwrites Goose storage after the call,
checks exact bytes and disconnect cleanup, and stops with a completion queued.
See roadmap/B362.md and build/gathered-output/checks.json. The existing stream/
compression and keep-alive regressions pass. Compiler static/dynamic fragment
arrays, borrowed asynchronous Goose storage, TLS and throughput gains remain
unqualified; ordinary kernel/TCP copies are not eliminated by gathering.

## Single-root application worker launcher

B371 now connects these owners to one bounded native ingress listener.
`application_workers.goose` is appended to the canonical single-root host only
for an explicit workers=2..16 build. Root owns signals/listener; each Goose
worker owns its loop and receives descriptors via a bounded async queue. An
adopted connection holds one quota reservation until its final native handle
release, including all keep-alive epochs. Failed descriptor adoption leaves
close/release to the broker. Stop notification uses mutex-protected lifecycle
state rather than reading another thread's libuv handle flags.

Known DB/auth packages and linked provider markers are rejected, following
Toby's selected scope. Shared provider services are still pending. Native
codecs are owner-local, with lazy Goose gzip/zlib storage and native Brotli;
caller-owned encoding keeps the legacy singleton gzip module out of worker
responses. Connection capacity is divided among workers, and auxiliary work
remains bounded across them. Output/event/Brotli memory bounds are per-owner,
so total memory is not implicitly capped at a single owner's limit.

See [B371](../roadmap/B371.md) for supported profiles, remaining limits and
`tests/application_workers.py` for the focused normal-pipeline/native proof.
The B370 state-image increment also borrows the existing State[1] image during
document serialization instead of constructing a second image; byte parity
passes without claiming zero-copy serialization or measured throughput gains.


December31 B370 capacity increment: connection-pointer tables are allocated from
the configured owner quota and released after drain. The fixed8192 numeric slot
namespace remains in request IDs, but lookup rejects indices outside the actual
owner table before access. Keep-alive retains its slot. Worker quotas therefore
bound aggregate pointer-table entries to the configured total instead of8192
per worker. Diagnostic slot_capacity/slot_bytes reflect this table only, not RSS.

B114 complete prerender caches now optionally include Brotli. Build-time encoding
uses a local bounded native Brotli owner with no running transport requirement;
cache delivery uses stored availability, never codec probing. Identity payloads
retain a16MiB budget and all encoded variants share another16MiB budget.


B370's following request-buffer increment removes the inline request buffer from
Conn, lazily reads into native-owned storage and reuses it through an owner pool
of at most min(capacity,8). Live/closing plus pooled inputs obey the owner quota;
a still-closing connection continues to consume this input budget. Keep-alive
returns storage only after its final response write; final close returns it
once. Auxiliary Op reads are unchanged. Diagnostics expose input_live,
input_pool_count/input_pool_bytes, input_allocations and input_reuses. This
preserves Goose/C lifetime boundaries and removes an inbound temporary copy,
without claiming zero-copy I/O or measured throughput gains.
