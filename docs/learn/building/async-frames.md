---
title: "Async frame storage / Gandr"
description: "Bounded compiler-generated async frames with explicit initialization costs."
eyebrow: "BUILDING APPS"
---

# Async frame storage

Generated async work uses bounded owned frames and reuses their storage safely.

The scalar async compiler uses a bounded frame table for suspended calls. A
frame owns its continuation state, task tickets and result values across an
event-loop turn. Reusing a frame clears its cells in place and preserves the
generation and cancellation checks supplied by the task runtime.

This keeps initialization work explicit and avoids constructing a populated
temporary frame for every slot. The bounds remain part of the current profile;
this is a storage-cost improvement, not an unbounded async graph.

The optimization has native layout evidence. Browser builds continue to use
the existing Wasm memory and activation limits, so the native byte measurements
should not be read as a browser-size or end-to-end latency claim. Async
semantics, stale-result rejection and completed-state resumption are unchanged.

In the current layout probe, the generated two-frame/seven-value profile has a
582-byte frame and a 65,210-byte program, compared with 4,458 bytes and
135,374 bytes for the previous fixed-runtime frame/program layout. The probe
also covers three-frame and six-frame generated profiles, repeated helper
call-sites and native/browser conformance. These are build artifacts for the
pinned toolchain, not a latency benchmark or a promise that every application
has the same layout.

See the [async compiler reference](../../reference/async.md) for the authoring
contract and the [async capacity example](../../../examples/async/WideSignals.gsx) for
the current supported signal bound.


## Where waiting work lives

A waiting request keeps its inputs, task identity and continuation position
in the component or request owner's preallocated records. The scheduler
returns to the event loop; a later event advances those records. The original
function call does not remain suspended on the execution stack.

Owners outlive individual scheduler calls. Browser state currently lives in
module-level storage, while native request slots retain their owners until
completion or cancellation. A queue entry identifies the saved work; its
results and text belong to the owner's stores. There is no thread stack per
request, and finishing tasks may reuse their slots in completion order.


Goose's data stacks are separate storage from the active chain of function
calls. A scope can own data without placing all its bytes in that scope's
execution-stack frame. Our fixed async slots currently also use static
module/request tables. See [Goose's memory model](https://aardappel.github.io/goose/index.html#one-memory-model-data-stacks-freed-at-scope-exit)
for the upstream distinction; the continuation and task-owner behavior above
is Gandr's implementation.
