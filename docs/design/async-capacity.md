# Async-view capacity (B233)

The async-view profile now permits up to eight async signals in one static
owner. The lowerer retains its internal sixteen-signal ceiling for future
profiles, but browser-safe async-view ownership is capped at eight. Reactive state remains bounded
by the 63-field page limit, readiness/dependency masks remain `u64`, and the
generated owner allocates exactly one job per declared async signal. This is a
capacity extension, not dynamic ownership or an unbounded scheduler.

The generated runtime still bounds each function program at sixteen frames,
64 value/control slots and 32 task nodes. The deployed browser Wasm remains
limited to the established 256-page budget. Applications should keep the
number of signals appropriate to the page; generated size and state memory
scale with the number of jobs.

`examples/async/WideSignals.gsx` and `tests/async_capacity.py` verify eight
independent signals, native completion, client Wasm generation and coherent
publication after completion in reverse order. In the current pinned build,
the generated eight-signal client Wasm measured 121,580 bytes and the runtime
memory buffer stayed within the 256-page (16 MiB) deployment ceiling. A
sixteen-signal generated client was also built, but actual browser execution
failed with `activation stack exhausted`; it is therefore rejected by the
async-view guard rather than claimed as supported. The native proof admits 16
underlying requests (each `loadPair` fans out to two), completes them in
reverse order and reaches a valid coherent view.
The same native proof stages a second source update before the first update
completes, rejects the stale ticket, and verifies that only the current
generation can publish.
The Chromium/Firefox proof also clicks the canonical `Next` button, holds all
16 refresh requests, fulfills them after fan-out, verifies the rendered value
changes, and repeats resumption while checking the runtime memory buffer.
