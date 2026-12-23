# Keyed callback flush scopes

The existing `flush() { ... }` syntax is supported in synchronous callbacks
owned by keyed rows. A callback enters only when its owner is active and its
event generation matches the owner generation. The generated callback checks
the same identity after every flush drain before executing later statements.

This matters when a parent-owned callback changes the keyed collection during
its flush. The initiating row may be retired or its slot may be reused; later
callback statements and the stale event must then perform no writes. A parent
callback still retains its own authority while the initiating row is active.

Void and return-valued scopes, including nested scopes, preserve the existing
staged-write contract: the scope drains committed writes before the receiving
assignment continues. DOM publication remains before effects. The first slice
does not permit callback bodies to invoke another callback, and async-view,
server-action and collection profiles continue to reject callback flush scopes.

The source-backed proof is `examples/reactivity/KeyedCallbackFlush.gsx` with
`tests/keyed_callback_flush.py` and `.mjs`. It covers row reordering, parent
collection replacement, stale generation rejection, exact row host text and
effect ordering, plus native and executed-Wasm behavior.
