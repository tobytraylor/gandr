---
title: "flush / Gandr"
description: "Publish staged event writes through the supported scheduling path."
eyebrow: "REACTIVITY REFERENCE"
---

# flush

Publish staged event writes through the supported scheduling path.

## Default scheduling
Browser event writes normally publish in a microtask. Sources and memos commit before DOM bindings and effects. Multiple writes in the same event can accumulate without exposing partial committed state.

## Explicit publication
The synchronous event profile accepts flush() to publish queued writes immediately. The generated async owner also has a host flush entry that starts a held refresh, but cannot force unavailable data to resolve synchronously.

## Bounded async-view event scopes

The static `--async-view` profile also accepts an existing event `flush() { ... }`
scope. Its owner-aware boundary publishes ready sources/results before the event
returns and runs DOM publication before dependent effects. If an async result is
still pending, the previously published frame remains visible; queued newer
writes are retained and later refreshes may supersede the pending work. A
callback argument is copied at each invocation entry, and a retired owner or
generation aborts the remaining event tail.

This is a code-only bounded slice, shown by
`examples/async/FlushView.gsx` with `FlushViewFunctions.gsx` and
`signal-capabilities.goose`. It does not complete I/O synchronously and does
not add `onFlush`. The same static profile also qualifies scalar server-function
RPC at this boundary: native SSR runs the generated server body, while the
generated client sends a typed POST and retains the prior frame until the
response is ready. See [`FlushComponent.gsx`](/learn/examples/server-function-flush)
and `server_function_flush.py` (`tests/server_function_flush.py`). This
proof uses mocked fetches with actual Wasm. The additional
`tests/server_function_flush_http.py` runs the same callback source through real
loopback HTTP in Chromium and Firefox, including cancellation reaching the native
backend. This controlled test host does not establish production deployment. The code-only teaching group is [server-function-flush](/learn/examples/server-function-flush).
Action/onSettled bodies, collections, dynamic owners and
general async-dependent [`latest`](latest.md) remain outside this qualified slice.

## Ordinary events on action pages

A static `--actions` page also accepts statement and return-valued flush scopes
in ordinary local event handlers. Local values publish inline, with DOM updates
before effects, even while a server action is pending. The action result remains
unchanged until its response settles. A return-valued scope queues its copied
result after that drain, and owner disposal stops the rest of the handler.

The handler that launches a server action retains its restricted assignment
prefix and cannot flush before the final action call. This does not introduce
async transaction scopes, `onFlush` or `onSettled`. See the
[source-backed action-flush example](/learn/examples/action-flush) and
`tests/action_flush.py` for native/generated-Wasm evidence.

## Lifecycle callbacks

For admitted static owners, `onFlush() { count += 1; }` registers one callback
after the current publication and ordinary effects. It does not wait for
pending requests. `onSettled() { ready = true; }` waits for owner settlement;
callback reads retain the settled snapshot while writes join the continuation.
`flush()` inside `onSettled` is rejected. See the current limits and source
example in [lifecycle scheduling](https://github.com/tobytraylor/gandr/blob/main/docs/design/lifecycle-scheduling.md).

## Synchronous scopes
Use [`flush() { ... }`](flush.md) for a synchronous scope. Writes remain staged inside it;
the scope drains when its block finishes. A nested scope drains independently,
so its outer continuation can read the newly committed values. [`latest(...)`](latest.md)
still previews staged values without publishing them.

<!-- gandr:example {"ref":"ExampleFlushScopesPlayer"} -->

**`examples/reactivity/FlushScopes.gsx`**

```gsx
// Synchronous flush scopes use Goose trailing blocks and committed reads.
fn App() {
    signal count = 0;
    signal insideSeen = -1;
    signal afterInner = -1;
    signal afterScope = -1;
    signal previewed = -1;
    effect(count) { value => print("effect=", value); }
    return (
        <main>
            <p>Count: {count}</p>
            <p>Committed read inside scope: {insideSeen}</p>
            <p>After inner scope: {afterInner}</p>
            <p>After outer scope: {afterScope}</p>
            <p>Staged preview: {previewed}</p>
            <button
                onClick={
                    () => {
                        count = 1;
                        flush() {
                            insideSeen = count;
                            count = 2;
                            previewed = latest(count);
                            flush() { count = 3; }
                            afterInner = count;
                        }
                        afterScope = count;
                        flush() {}
                    }
                }
            >Nested flush</button>
        </main>
    );
}
```
<!-- /gandr:example -->

## Return a value before publication

A synchronous scope can supply the result of a direct signal assignment. Its
final expression is evaluated and copied **before** the scope drains. Ordinary
reads still see committed values; [`latest(...)`](latest.md) previews queued
values. The receiving assignment stages its copied result after that drain.

In this example, Committed number becomes `0` while Count reaches `4`;
Projected number and After the drain become `4`. Committed text retains `old`
after Current text changes, and the projected text retains the owned Unicode
value. Current flag becomes `true` while its committed snapshot stays `false`.
The effect runs after the DOM changes for the publication that changed its
trigger, even when later statements will publish another value.

<!-- gandr:example {"ref":"ExampleFlushValuesPlayer"} -->

**`examples/reactivity/FlushValue.gsx`**

```gsx
fn App() {
    signal count = 0;
    signal ordinary = -1;
    signal seen = -1;
    signal after = -1;
    signal label = "old";
    signal labelOld = "none";
    signal labelSeen = "none";
    signal flag = false;
    signal flagSeen = false;
    effect(after) { value => print("effect=", value); }
    return (
        <section>
            <p>Count: {count}</p>
            <p>Committed number: {ordinary}</p>
            <p>Projected number: {seen}</p>
            <p>After the drain: {after}</p>
            <p>Current text: {label}</p>
            <p>Committed text: {labelOld}</p>
            <p>Projected text: {labelSeen}</p>
            <p>Current flag: {flag}</p>
            <p>Committed flag: {flagSeen}</p>
            <button onClick={
                () => {
                    count = 1;
                    ordinary = flush() {
                        count = 2;
                        count
                    };
                    seen = flush() {
                        count = 3;
                        flush() { count = 4; }
                        latest(count)
                    };
                    after = count;
                    labelOld = flush() {
                        label = "queued";
                        label
                    };
                    labelSeen = flush() {
                        label = "π 🪿";
                        latest(label)
                    };
                    flagSeen = flush() {
                        flag = true;
                        flag
                    };
                }
            }>Flush value</button>
        </section>
    );
}
```
<!-- /gandr:example -->

## Flush from an owner callback

A child can invoke a synchronous void callback that publishes its owner's
writes. Inside that callback, a return-valued scope follows the same ordering:
copy the final expression, drain, then stage the receiving assignment. Here the
projected number becomes `2`; committed text retains `old` after current text
changes to Unicode. The callback keeps its original owner's write authority.

<!-- gandr:example {"ref":"ExampleCallbackFlushPlayer"} -->

**`examples/components/CallbackFlush.gsx`**

```gsx
fn Child<onChange: fn(i64)>() {
    return
    <button onClick={() => onChange(1)}>Run callback</button>
    ;
}

fn App() {
    signal count = 0;
    signal seen = -1;
    signal label = "old";
    signal labelSeen = "none";
    effect(seen) { value => print("effect=", value); }
    fn parentChange(value: i64) {
        count = value;
        flush() { count = 1; }
        seen = flush() {
            count = 2;
            latest(count)
        };
        labelSeen = flush() { label = "π 🪿"; label };
    }
    return (
        <section>
            <p>Count: {count}</p>
            <p>Projected number: {seen}</p>
            <p>Current text: {label}</p>
            <p>Committed text: {labelSeen}</p>
            <Child onChange={parentChange} />
        </section>
    );
}
```
<!-- /gandr:example -->

## Keyed callback ownership

Keyed event callbacks check the initiating row or callback owner's generation
before and after each synchronous drain. If a flush retires that row, its
remaining callback and event statements stop before they can write into a
reused slot. Parent-owned and row-local callbacks retain their separate write
authority while the row survives; reordering retains its identity.

Click the row's second **Run** button to publish its local value, then **Retire**
to replace the rows. The retired event's later `local = 99` assignment never
runs. Reverse and Remove are disabled once fewer than two rows remain.

<!-- gandr:example {"ref":"ExampleKeyedCallbackFlushPlayer"} -->

**`examples/reactivity/KeyedCallbackFlush.gsx`**

```gsx
struct User { id: i64 }

fn userKey(user: User) -> i64 { return user.id; }

fn Forward<onChange: fn(i64)>() {
    return
    <button onClick={() => onChange(1)}>Run</button>
    ;
}

fn Row<onChange: fn(i64)>(user: User) {
    signal local = 0;
    effect(local) { value => print("row-effect=", value); }
    fn rowLocal(value: i64) {
        local = value;
        local = flush() {
            local = value + 1;
            flush() { local = value + 2; } local
        };
    }
    return
    <li>
        <span>{local}</span>
        <Forward onChange={onChange} />
        <Forward onChange={rowLocal} />
        <button onClick={() => { onChange(1); local = 99; }}>Retire</button>
    </li>
    ;
}

fn App() {
    signal total = 0;
    signal users = [User { id: 1 }, User { id: 2 }];
    fn parentChange(value: i64) {
        total = value;
        flush() { users = [User { id: 3 }]; total = value + 2; }
        total = value + 4;
    }
    return
    <main>
        <p>{total}</p>
        <button
            disabled={users.len < 2}
            onClick={() => users = [users[1], users[0]]}
        >Reverse</button>
        <button disabled={users.len < 2} onClick={() => users = [users[1]]}>Remove</button>
        <ul>
            <For each={users} keyed={userKey}>
                {user =>
                    <Row user={user} onChange={parentChange} />
                }
            </For>
        </ul>
    </main>
    ;
}
```
<!-- /gandr:example -->

## Collection event scopes

The client-only `--collections` profile accepts the same trailing-block spelling.
Nested scopes publish their staged updates at block return. Returned i64/bool
expressions are copied from committed reads before the drain; the receiving
assignment is queued afterward. A removed row or disposed view stops the
remaining handler. Invalid duplicate-key drafts retain earlier accepted staged
updates. See [CollectionFlushScopes.gsx](/learn/examples/collection-flush-scopes)
and [the collection contract](https://github.com/tobytraylor/gandr/blob/main/docs/design/client-collections.md). This does not
add [`latest`](latest.md), async suspension or drains across an active raw draft borrow.

## Limits
The async-view and client-collection event-scope slices are bounded. A
flush cannot force pending I/O to finish. Returning scopes currently target only scalar or owned text signals in direct
synchronous event handlers or supported void callback bodies, including bounded
keyed callbacks. Record/list targets, broader returning projection callbacks and
`onFlush` are not qualified by this slice; this bounded slice is not full Solid
2.0 conformance.

## Related entries
See [latest](latest.md) for preview without publication, the [reactivity guide](../learn/concepts/reactivity.md), and [rendering](../learn/building/rendering.md) for held async views.
