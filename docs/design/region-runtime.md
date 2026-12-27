# Component output runtime

First runtime slice implemented December 7, 2026. The code is ordinary Goose and compiles natively and to Wasm. It implements the immediate-region/progressive-output contract from the [design discussion](par-design-discussion.md), before general async GSX lowering.

The owned state is called `ComponentInstance`, and its public identity is `OutputHandle`. These describe component work/output, not Goose memory arenas. The existing `regions` directory, module and demo URL are retained for continuity.

## Run and inspect

```bash
python3 scripts/build-reactor.py
make run
```

Open `http://127.0.0.1:5575/regions`. The page offers concurrent requests, one I/O permit, slow consumption, child failure, task timeout and disposal. Its preview shows the shell and placeholder slots before real HTTP data arrives, then installs deferred child HTML in the correct positions. The trace exposes output/patch boundaries and bounded queue counters.

This browser example runs the Goose renderer in Wasm and sends packets directly across the host boundary. **It is not yet a native streaming-HTTP SSR implementation, an SSR resumption test, or compiled async GSX.** The native conformance executable exercises the same runtime, producers and serializer with controlled task completions. Existing B003 adapters supply the real browser HTTP operations.

## Source

| File | Responsibility |
| --- | --- |
| [regions.goose](../../packages/runtime/output/regions.goose) | Immediate identities, scoped parentage, typed output, generic producer frames, scheduling, output credits, I/O admission and teardown |
| [renderer.goose](../../packages/runtime/output/renderer.goose) | HTML interpretation, shared deadline, nested placeholders, deferred patch framing and patch-size limit |
| [demo.goose](../../packages/runtime/output/demo.goose) | Explicit Dashboard/Profile/Orders producer frames using the B003 typed-task runtime |
| [client.goose](../../packages/runtime/output/client.goose) | Wasm capabilities, host task dispatch, clock and bounded packet pulling |
| [region-view.js](../../packages/browser/region-view.js) | Host-side byte/DOM placement adapter and demo controls |
| [conformance.goose](../../packages/runtime/output/conformance.goose) | Shared native/Wasm lifecycle, scheduling and backpressure cases |
| [regions.mjs](../../tests/regions.mjs) | Cross-target comparison, real browser HTTP/placement, cancellation and memory checks |

## Current runtime contract

`runtime(Config)` owns up to 32 allocated region slots. An `OutputHandle` carries owner, slot and generation. `handle(runtime, slot)` returns the allocated generation; constructing an owner/slot pair does not grant authority. Explicitly reclaimed slots can be reused with a fresh generation. Old handles, leases and renderer targets cannot affect a replacement. This is output-runtime groundwork for B002/B007, not runtime-sized GSX ownership.

The ordinary-Goose factory is `output(runtime, frames, parent, argument, Init)`. `Init` is a compile-time function argument that creates owned producer-frame state; the region is immediately registered as ready. It returns without waiting for output or I/O. `service(runtime, frames, context, budget, Step)` runs ready producer steps, fairly and within an explicit turn budget. Initializer/step functions are specialized, not stored runtime function pointers.

The demo uses explicit frame fields and program counters. This is the first helper/runtime form, **not the eventual authoring API** `output(parent, arg) { out, value => ... }`. Automatically generating those frames from async functions and trailing blocks remains B004. Reads do not activate component work: the demo pumps registered producers before consuming output, and all three eligible HTTP requests start before completion.

Each region exposes a single-consumer FIFO of renderer-neutral `Node` records:

- `text(bytes)` or `text(bytes, tag)` produces a text or leaf-element node.
- `child(handle)` references a child fragment stream.
- `child(handle, tag)` wraps that child sequence in an intrinsic element.

This slice supports six fixed tags (`main`, `section`, `h1`, `p`, `footer`, `div`) and owned text up to 128 bytes. There are no arbitrary attributes or raw-HTML nodes. Children must belong to the emitting region, and each child may attach once. The renderer claims streams once, rejecting a second reader, and pins those generations until it closes. These are runtime checks; general compile-time affine handle checking remains B050. Low-level `take` is an internal/explicit-consumer primitive, not a statically enforced reader capability.

`emit` returns `OK`, `BLOCKED`, `INVALID` or `CAPACITY`. A blocked emission changes neither the FIFO nor the producer's position; the step must retain its node inputs and retry after wakeup. The demo follows that contract. `take` frees credit and wakes parked producers. No callback/microtask is allocated per node.

`finish` ends only that producer's initial sequence. It leaves queued output available and children alive. `accepts(runtime, handle)` checks lifetime authority for parentage (LIVE or DONE); `live` checks a producer that may still emit. New children may therefore be created under a finished parent, while cancelled/failed parents reject them. It refuses completion while the region still holds its own I/O permits. `cancel`/`fail` terminalize a subtree, clear queued output, release its permits and prevent late emission. The application adapter cancels corresponding B003 tasks; the demo performs that cleanup before draining host cancellation commands. A region runtime is not itself a transport and cannot cancel an unknown socket without its adapter.

### Explicit reclamation

Completion leaves output available; it does not free a slot. The host must finish consuming the child range, acknowledge removal with `detach(runtime, parent, child)`, and release retained renderer readers before calling `reclaim`. Reclamation rejects live producers, queued output, attached ranges, readers, active permits and unreclaimed descendants. Children are reclaimed before parents. Cancellation clears queued producer output but does not acknowledge host removal. A renderer releases its claims when it closes, and its deferred/attached state retains full generations.

The matching renderer, HTTP serializer and browser packet adapter use `owner-slot-generation` placement markers. Update them together; the earlier owner/slot marker is incompatible. Native and executed O2 Wasm share the focused checks in `tests/output_lifetimes.py`. Dynamic row membership, compiler-generated retirement and native streaming SSR remain separate work.

## Backpressure: more than stream capacity

The prototype bounds several independent resources:

1. **Producer/frame admission:** configured region count, at most 32, with explicit capacity failure instead of an unbounded queue.
2. **Per-region output:** at most four owned node records, configurable downward.
3. **Global buffered output:** item and record-byte credits. Each record charges 160 bytes, including its fixed text buffer/metadata, not just the number of text characters.
4. **Progress credit:** reserve one record for every other potential/live empty producer. Hidden child output cannot consume the capacity needed for a parent to expose its child reference. Configuration must cover at least one record per possible region.
5. **I/O admission:** up to 32 generation-checked leases, configured independently of the scheduler. An I/O lease is returned when that operation completes, before waiting to publish output. Duplicate/stale releases are rejected. A frame processes completed operations before trying to acquire additional permits; even a two-request component progresses with a global limit of one.
6. **Scheduling:** one coalesced ready bit per region plus a round-robin cursor. Full-output/I/O waiters park instead of spinning or growing a task queue. A blocked parent does not hold an execution slot needed by its children.
7. **Placement assembly:** HTML packets hold at most 1 KiB; one deferred patch assembly is limited to 32 KiB on both Goose and host sides. An oversized patch fails closed and disposes request-owned work.
8. **Host operation bodies/debug history:** the existing HTTP bridge bounds each response at 16 KiB and active operations at 32. Its diagnostic trace is now bounded (default 1024 records); the page trace is bounded to 200 packets.

The demo configures eight possible regions, twelve buffered records/1920 record bytes, two records per region and three I/O permits (one in the admission example). These counters describe occupied logical buffers. The runtime currently uses fixed-capacity slabs, so the counters are **not total process memory or allocated slab size**. Wasm tests verify reuse of the configured 16 MiB memory, not a claim that all these structures occupy only 1920 bytes.

This is not yet a proof of deadlock freedom, a general task-group scheduler, byte-stream transport backpressure, connection-pool fairness or CPU preemption. Producer steps must remain bounded/cooperative. Individual oversized records are errors, not indefinitely blocked writes. External source chunk streaming remains separate: the current HTTP capability reads a bounded whole numeric response for the demo.

## Rendering and completion

The renderer traverses typed structure and child references, draining ready static content immediately. One absolute deadline starts at `renderer(..., start, waitBudget)`; it is not restarted for each child. At a pending stream frontier after that deadline, the renderer emits a stable `<template data-region="owner-slot-generation">` anchor and continues the surrounding structure. Computation remains active.

Later output becomes `BEGIN_PATCH`, bounded HTML packets and `END_PATCH`. The adapter inserts completed fragments before that region's anchor. An anchor remains until `FINAL`, allowing successive output items to append in order. New nested region anchors can be installed by a parent patch and filled independently afterward. Failed regions produce an error fallback/status; cancellation removes the pending region without reporting application failure.

The protocol distinguishes end of the shell, end of each initial producer, and terminal deferred-region status. It can interpret progressively emitted initial child sequences. It does **not** define general reactive replacement, keyed moves/removal, event-binding resumption or mounted-region lifetime completion. Those must extend the protocol explicitly rather than treating every signal change as append-only output.

Tag names are fixed and dynamic text is escaped by Goose before HTML placement. The first slice does not expose arbitrary HTML/attributes. Stream payload bytes are bounded, but a general UTF-8 text decoder across arbitrary byte chunks remains future work; demo data is decoded to integers.

## Validation

```bash
python3 scripts/build-reactor.py
npm test -- --regions-only

python3 scripts/build-regions.py --sanitize
ASAN_OPTIONS=detect_leaks=0 UBSAN_OPTIONS=halt_on_error=1 build/regions-conformance-asan
```

The focused suite checks identical native/Wasm semantics, 4000 FIFO outputs under two-record slow-consumer pressure, bounded ready wakeups, lease reuse, ancestor progress credits, nested late patches, shared deadlines, typed task integration and real Chromium/Firefox placement, errors and disposal. [Focused evidence](../../results/regions-checks.json), [sanitizer evidence](../../results/regions-sanitizer-checks.json). LeakSanitizer remains disabled because of the environment's ptrace restriction; ASan/UBSan run normally.

## Next implementation boundary

Generate the producer frames from a supported async function/component subset in the Goose compiler (B004), preserving these semantics rather than introducing another fixed graph. Then connect native incremental HTTP writes and client handoff (B020), followed by reactive output/boundary semantics (B005/B006/B007). The illustrative source in [component-stream-example.md](component-stream-example.md) remains a design target, not accepted compiler input.

## Immediate-slot discussion

The renderer constructor accepts budget0. On an unresolved live stream, the
shared-deadline check then permits an anchor immediately, followed by later
patches. This expresses the user's proposed zero-wait policy without a new
mechanism. A bounded ready-producer pass can avoid unnecessary slots for work
that is already synchronous/ready while preserving fairness and first-flush
progress. Positive initial waiting remains an optional optimization proposal,
not a newly selected default. No pending-work resumption ABI or native streaming
HTTP implementation is established by this policy discussion. See the latest
Par discussion and B020.
