# Stale task completions and the browser clock

`packages/browser/task-bridge.js` keeps each in-flight fetch associated with
its complete `(owner, slot, generation, store)` identity. Cancellation,
replacement and disposal remove that identity before aborting the host request.
An adapter is allowed to ignore `AbortSignal`, so a promise can still resolve
after its task has been canceled.

The completion path checks that the same job object is still present in the
pending map before entering `createStreamClock().run()`. This ordering matters:
the clock advances the current Wasm scheduler before invoking `api.completed()`.
Rejecting a stale completion only inside `api.completed()` would therefore let
old I/O advance and render the replacement scope. Stale completions are marked
`accepted:false` for trace compatibility and do not call the clock or the
Wasm API.

The bounded regression in `tests/task_stale_completion_clock.mjs` uses the
generated task Wasm application and a controlled fetcher that ignores abort.
It covers replacement and disposal, checks that render callbacks do not gain a
stale extra turn, and then completes the replacement requests normally. The
continuation timer path retains its separate owner/timer guard.
