# Async frame layout

The compiler-generated scalar async profile uses bounded, generated storage.
A program admits at most 16 live function frames, each with at most 64
value/control cells, and the shared task limits documented in
[async-compiler](async-compiler.md). The compiler derives each profile's
fixed frame count from recursive call-site multiplicity across every emitted
callable entry (including repeated concurrent calls to the same helper), and
derives its value count from the largest callable expression set. Both counts
are clamped to the existing 16/64 ABI bounds and never fall below one.

The frame runtime now avoids copying a fully initialized frame when a program
is created or a slot is reused. A frame is created with its default storage,
and `reset_frame` initializes the scalar header and clears the cells in place.
In particular, the 64 task records are no longer copied from a temporary frame
on every spawn. This preserves task tickets, stale-generation checks,
cancellation and payload ownership while reducing constructor work and making
the copy boundary explicit.

This is a storage and initialization optimization, not a semantic change. The
fixed arrays remain bounded because generated evaluators address their cells
by compiler-assigned indices. The canonical runtime operations are generic over
the generated fixed `Program`/`Frame` types, so scheduling, cancellation,
stale-generation checks and payload ownership remain shared between native and
Wasm without copying the runtime into each output.

Focused evidence (December 15, 2026) includes native/Wasm scalar conformance,
record-argument and action builds, and 46 async-signal checks. Chromium and
Firefox both pass refresh, resumption, cancellation and memory-stability
checks for the eight-signal profile; the capacity proof builds a 123,215-byte
client artifact. A native C layout probe reports the legacy
16×64 `async_frames::Program` at 135,374 bytes versus 65,210 bytes for the
generated 2×7 `compiled_async::Program` (legacy/generated Frame: 4,458/582
bytes). The generated profiles remain within the 256-page browser budget;
these are artifact/layout measurements, not performance claims. Re-run
`python3 scripts/build-async.py` and `node tests/async_signals.mjs` when
changing this layout.


## Persistent storage and execution

An async frame is ordinary owned Goose data, not a suspended thread stack.
The task Scope holds a bounded queue of Work records and checked task tokens;
result cells and rich payload bytes live in the program's owned stores. The
queue identifies work, while the generated frame retains its inputs, ready
bits and continuation position. The scheduler call returns between events.

Browser owners currently live in module-level state; native adapters retain
request owners in reserved request slots. Their storage outlives the short
scheduler calls that borrow it. Finishing or cancelling work reuses slots
without requiring task completions to follow call-stack order. This is the
preallocated Goose storage model, not an additional heap or one execution
stack per async operation. Goose data stacks are an allocation/lifetime
mechanism distinct from the active chain of function calls.

Current continuations stay with the instance/worker owning their records and
I/O registrations. Transferring a live continuation between workers is not
implemented; a host may delegate operations and return completions to that
owner. Server-side Wasm worker/instance deployment remains B027 design work.
