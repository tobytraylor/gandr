# B246 async frame/copy review

Read-only review of the current generated model and runtime sources on December
16, 2026. No compiler, runtime, build, benchmark, or toolchain changes were
made.

## Findings

### 1. Payload-store handoff is a potentially large value copy

`src/compiler/async.goose:560` generates `begin_arguments` with
`m.payloads=payloads`. `async_values::Store` is an `Object[64]` plus an 8 KiB
byte arena (`src/runtime/tasks/async_values.goose:4,12-13`). Goose value
assignment therefore has the shape of a bounded multi-kilobyte struct copy,
even when the normal scalar/browser call supplies the default empty store.
The same handoff is visible in generated
`build/async_checkbox/async_checkbox_model_tasks.goose:133`.

This is not automatically a bug: the Program must own payloads across
suspension and cannot retain a caller-owned reference. The minimal follow-up
proof should inspect generated C for the actual assignment at `-O2`, compare
empty-store and nonempty-record calls, and verify that any proposed ownership
transfer preserves cancellation, refresh, and result-handle lifetime. Do not
replace it with a reference without an explicit Goose ownership contract.

### 2. Object construction copies an eight-cell temporary

`src/runtime/tasks/async_values.goose:14-17` constructs `obj` with
`Object { typ, count }`, fills `obj.cells`, and then assigns
`s.objects[s.count] = obj`. This can copy all eight `i64` cells for every
record/text handle, including unused cells. It is on the result path used by
`async.goose:424-425` and `async_values::put_text:19-22`.

The bounded, low-risk candidate is a generated/native proof comparing this
path with direct writes to `s.objects[s.count]` (fields first, then the used
cells), including Wasm result parity and capacity/failed-allocation behavior.
Only change it if emitted C confirms the temporary survives optimization; the
source-level temporary may already be scalar-replaced by the C compiler.

### 3. Frame reuse deliberately clears every value slot

`src/runtime/tasks/async_frames.goose:37-45` resets all `values`, `ready`,
`enabled`, `started`, `waiting`, and `tasks` entries on every frame reuse.
Generated frames retain the same fixed arrays (`build/async_checkbox/
async_checkbox_model_tasks.goose:12,41-90`). This is a real O(values-per-frame)
initialization cost, but it is also the stale-task and stale-result safety
boundary: skipping a flag reset could allow an old task/result to be observed
by a new generation.

A safe future proof is a generation-stamped frame-state experiment that checks
the generated C/Wasm size and repeated-refresh behavior before considering it.
It would need to preserve cancellation draining, stale-generation rejection,
and the current bounded frame layout; no implementation is justified from
source inspection alone.

## Optimizations not counted as retained copies

`empty_frame()` in `async_frames.goose:31-36` documents the intended cheap
default construction, but current generated models use `frames:[Frame{}; N]`
(`async.goose:487`) and the runtime `empty()` uses the same form
(`async_frames.goose:47-49`). Without emitted C, this cannot be called an
extra runtime copy: the C compiler may lower it to static/zero initialization
or a bulk clear. It should be checked together with candidate 3 rather than
claimed as a measured cost.

No speedup claim is made. The highest-value next proof is emitted-C inspection
of candidates 1 and 2, followed by a focused repeated-refresh/cancellation
proof if candidate 3 is pursued.
