# Callback argument snapshots

Default synchronous component callbacks materialize a non-void event argument
once at each callback-invocation entry. The callback parameter therefore
observes that invocation's entry value, even if an earlier callback statement
calls `flush()` and commits a signal that was used to compute that argument.
Each callback invocation receives its own block-local snapshot; two calls in
one event may legitimately observe different committed values after the first
call flushes. Repeated calls in later events evaluate the current argument
again.

This is a compiler lowering rule, not a new API or a borrowed-value escape.
Scalar values use the existing storage representation, while owned text and
declared records follow the existing copied-value conventions. If an argument
uses `latest(...)` and its preview is invalid, the generated guard restores its
existing pre-event queue before callback writes. This path has not yet had a
dedicated reachable fixture. Owner and generation checks remain
around the materialized callback block, and disposal rejects later events.

The source-backed `CallbackArgumentSnapshot.gsx` proof calls a callback with a
live count, flushes a count update, then stores the callback parameter. Native
and executed Wasm both retain the entry values (`0`, then `1`) while the count
advances (`1`, then `2`). `tests/callback_argument_snapshot.py` also checks
native-image parity, repeated calls and disposal; `callback_flush.py` remains
the ordinary callback/return-valued-flush regression.

This does not add mutable callback parameters, escaping callbacks, or a general
borrow/lifetime system. Async, collection-profile and keyed returning-context
callbacks remain governed by their existing profile limits.

The native/Wasm fixture additionally covers a literal multibyte string returned
through a flush scope, separately from an already-owned string prop. Repeated
calls within one event receive independent lexical snapshots.

Boolean snapshots retain the canonical integer cell internally and recover a
logical boolean expression when read. Typed checkbox callbacks and a dynamic
boolean argument spanning a flush are both verified; using the integer cell
directly as a Goose condition is rejected by the backend compiler.
