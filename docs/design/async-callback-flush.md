# Async-view callback flush

The bounded async-view callback slice accepts static void component callbacks
whose body uses the existing event statements and `flush()`.  The callback is
lowered into the same owner event lane as a direct event: a ready, independent
local source can publish synchronously before the event returns, while writes
after that flush remain queued for the normal tail turn.

`examples/async/CallbackFlushView.gsx` also keeps an input-dependent async lane
pending.  Changing its input through a callback does not publish a mixed frame:
the committed input/result pair remains old until the replacement is ready.
The native and executed-Wasm proof is `tests/async_callback_flush.py` and
`tests/async_callback_flush.mjs`.

The source-backed slice does not cover returning callback projections, dynamic
callback values, keyed callback context, action-body flush, or arbitrary async
callback ownership. Those behaviors require separate proof; this entry does
not claim them rejected or implemented in every profile.

`CallbackRetireView.gsx` separately proves that a `Show` child retired by its
parent callback cannot publish the child’s later local write or accept its old
generation event. Its native and executed-Wasm proof is
`tests/async_callback_retire.py` and `tests/async_callback_retire.mjs`.

## December22 effect audit and reuse assessment

The existing CallbackFlushView source and native/Wasm proof already include
print-only effects. Their trace verifies DOM publication before each of two
flush effects, held async publication and disposal suppression. No additional
effect implementation was needed for that audit; general helper captures and
async cleanup retain their existing design gates.

[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were consulted again.
Directory listings alone do not establish an equivalent DOM/owner API, and no
replacement package was qualified; the closest task-planner source could not
be fetched in this pass. Reuse the existing generated publisher and its current
ordering proof rather than adding another effect engine.
