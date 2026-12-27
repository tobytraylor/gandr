# Lifecycle scheduling

Status: static-owner and synchronous row lifecycle foundations qualified under B002,
December27. This contract
uses the existing model write queue, owner publication and typed-task runtime.
The full B002 completion scope remains in progress.

```gsx
onFlush() { open = false; }
onSettled() { ready = true; }
```

Each executed registration schedules one callback. Repeated registrations are
distinct and preserve call order; neither form creates a recurring effect.
Component-level `onSettled` registers setup after the first stable client view.
Component-level `onFlush` is rejected: use `onSettled` for owned setup.

`onFlush` runs after the current drain's DOM publication and ordinary effects,
in the same microtask checkpoint before paint. Each callback creates a separate
update. It does not wait for pending async work. Independent local writes can
publish while a request is held; a callback connected to the held work through
a memo or effect joins that hold rather than exposing a torn view.

`onSettled` waits for the registering owner's pending work and publication.
Callback reads use the settled snapshot; callback writes enter the flush's
continuation. `flush()` inside that callback is rejected because the scheduler
is already draining. This is distinct from ordinary action-page event flush.

Callbacks read live component signals when they run; they do not keep borrowed
DOM events or invocation-local callback arguments alive. Unsupported captures
must produce a source-located diagnostic. Cleanup/escaping function returns
must likewise be supported explicitly or rejected, never ignored.

Registration queues are transient owner state, outside serialized SSR images.
SSR builds the view without executing lifecycle bodies. Client activation
registers owned setup once; disposal cancels remaining callbacks before they can
publish. Bounded queue exhaustion rejects registration without dropping earlier
callbacks or partially applying the triggering event.

The current implementation supports the default, private async-view and action
profiles with one static component, at most 16 hook sites and 16 queued
registrations. Callback bodies assign existing scalar or bounded string signals;
helpers, resources, borrowed callback arguments, nested hooks and nested flush
scopes are rejected. `latest` stays event-only. Dynamic/UI boundaries remain
open. The client-collection profile now separately supports component-level
`onSettled` setup and direct event `onFlush`/`onSettled` registrations for
synchronous row children. Separate global phase FIFOs retain registration order
across rows. Each flush callback publishes separately; settled callbacks share
the prewrite snapshot and one continuation. It accepts row-local scalar
assignments. Component row setup additionally accepts existing scalar handle
cleanup pairs, released on removal/disposal; event bodies cannot acquire them.
Named void zero-argument row functions expand into event/setup bodies before
validation and queue preflight. Arbitrary helper calls, function values, typed
parameters and returned callback values remain unsupported.
There are 16 static sites per template and 16 pending registrations per row
generation; event preflight rejects overflow before any event writes. Retained
keys run setup once; removal/disposal cancels their pending registrations. Row
callbacks can register nested one-shot hooks: settled descendants share one
prewrite snapshot/continuation, while flush descendants publish independently
afterward. Child capacity is reserved before the callback body; rejection skips
its writes and keeps sibling callbacks drainable. Only component-owned setup
may register cleanup pairs, including when nested hooks are scheduled. See [client collections](client-collections.md).

`tests/lifecycle_flush_callbacks.py` checks native and executed O2 Wasm ordering,
pending retention, DOM-before-effects, settled snapshot reads, disposal and the
source-located protected-phase diagnostic. `tests/lifecycle_profile_controls.py`
checks default/actions execution and atomic capacity rejection. These use a
controlled host, with no browser-engine or production-service claim.

The row setup slice is checked by `tests/row_state.py` with executed O2 Wasm;
client collection SSR/native rendering is not claimed. Scalar row setup cleanup
is covered, including disposal during acquisition. Wider owned captures/cleanup,
root collection lifecycle and asynchronous row settlement remain B002 work.

Async dynamic-owner integration remains open.
Toby selected full B002 completion, including runtime-sized membership,
collection draft reentrancy, suspended callbacks and async mutation transactions.
Those retain their shared dependency IDs, and the first lifecycle increment
does not close the parent. See [B002](../roadmap/B002.md).

References: Solid 2's [onFlush](https://docs.solidjs.com/reference/solid-js/lifecycle-actions/on-flush/)
and [onSettled](https://docs.solidjs.com/reference/solid-js/lifecycle-actions/on-settled/).
Both Goose library directories were revisited. The existing Gandr owner and
publisher are the reuse choice; a caller-driven task-DAG library does not supply
reactive publication or component lifecycle semantics.
