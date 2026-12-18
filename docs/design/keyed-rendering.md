# Keyed rendering: first implementation

The default resumable backend described here retains its bounded layout. The newer [experimental client collection profile](client-collections.md) emits one reusable template for runtime-sized rows and stored strings, but does not yet provide this backend's resumption or row-local state. Its separate evidence is used by [the framework benchmark](framework-benchmark.md).

December 8, 2026. This is the bounded record/collection slice of B009/B010, not full stores, general component ownership or GSX async lowering. Compiler and application state remain Goose; the browser bridge provides mechanical DOM range operations.

The integer/boolean baseline is [KeyedUsers.gsx](../../examples/reactivity/examples/KeyedUsers.gsx); the owned-text extension is [NamedUsers.gsx](../../examples/reactivity/NamedUsers.gsx). After the complete reactor build, visit [/solid/examples/keyed](http://localhost:5575/solid/examples/keyed).

```gsx
struct User { id: i64, name: string, enabled: bool }

fn userKey(user: User) -> i64 {
    return user.id;
}

// Inside the component's returned markup:
<ul>
    <For each={users} keyed={userKey}>
        { user => <UserRow user={user} /> }
    </For>
</ul>
```

## Authoring contract

Records contain `i64`, `bool` and bounded owned UTF-8 `string` fields, with every field initialized exactly once in a literal. Record values can be stored in signals, passed through typed read-only GSX props, read with field syntax, and replaced as whole values. Arrays contain one record type; literals infer that type. Collection reads support `.len` and bounds-checked indexing. An empty literal is supported when assigning to an existing typed collection source. String bytes participate in whole-record comparison and are copied into retained row state; this is not field-level dependency tracking.

`For` requires a named source collection, an explicit `keyed` selector, and exactly one named child block. The initial selector subset is `fn name(item: Record) -> i64 { return item.field; }`: one integer identity field, without arbitrary helper execution, effects or suspension. Record types must precede use. Inline selectors and general helpers are follow-ups.

The child block receives a live, read-only item binding. Passing it to a component preserves its item dependency. A changed record invalidates readers of that item as a whole. It does not notify sibling item bindings merely because a replacement collection was supplied. Components retain their setup state, including local signals and `untrack` seeds, while their key is retained.

Collection owners update a source by assigning a new record array. This follows the scalar staged-write contract: ordinary RHS reads see committed values, source writes stage, and a flush commits/reconciles before DOM updates and effects. Source record fields and collection methods are not writable through this slice: `users[0].age++`, `push`, `remove`, draft callbacks and writable aliases remain unsupported. Direct field-update sugar discussed in the design notes is not implemented.

## Identity and lifecycle

Keys are scoped to one `For`. Same key and new data update the existing item cell. Reorder retains row nodes, local state and live props. Removal detaches the row and deactivates its bindings/events/effects. Reinsertion creates fresh local state and a new generation even if storage is reused. Keys are signed 64-bit integers, not JavaScript object identities or memory addresses.

The generated model performs reconciliation, compares full records and owns scope generations. The host bridge receives placement/removal operations; it does not compute keys, retain application signal values or evaluate formulas. DOM templates delimit row ranges, allowing multiple sibling nodes per child. The bridge uses browser state-preserving moves where available, with input-focus/selection restoration as fallback.

Row events carry the generation in which their DOM was created. The model checks it before staging, and checks again after an explicit flush in a row handler. An old event cannot mutate a newly mounted row in the same slot. Plain unscoped event dispatch does not authorize row events.

There are no async producers, child timers, cleanup callbacks or task captures in this slice. Their cancellation/cleanup must be integrated with B003/B004/B007/B054 before claiming general owned async rows. Deactivation here covers the implemented synchronous state/binding/event/print-effect subset.

Duplicate keys in a staged edit report diagnostic code `1` and restore the event's previous pending writes, keeping the committed collection intact. A preceding explicit flush remains published. Initial malformed input and invalid resumed images are separately rejected. The diagnostic export is a prototype capability; an authored error boundary/diagnostic UI is not implemented.

## Bounds and implementation limits

- Eight item slots per `For`; the existing page-wide limit of 63 stored fields includes the row slots and local state. Capacity is a prototype bound, not a permanent language rule.
- Sibling lists are supported; nested `For` requires nested dynamic ownership and is explicitly rejected. References, nested record/array fields, async collections, derived/filter/sort collections, index bindings and fallback children remain unsupported. Bounded string fields are supported, but arbitrary strings/reference values and string keys are not.
- The compiler specializes row bodies into bounded slots. This validates live keyed behavior but grows code and reserves all slot state. It is not a general dynamic-template allocator. The initial example measured 347,189 bytes raw / 41,990 bytes gzip, with an 816-byte pointer-free native/Wasm state image. The preview serves raw Wasm; numbers must be refreshed after compiler changes.
- Replacing a whole collection still scans its bounded records to match keys and compare values. Selective subscriber notification does not imply constant-time reconciliation or property-level tracking. Arrays used outside `For` retain coarse root dependencies.
- Snapshot validation checks record booleans, collection bounds, duplicate keys, active slot/order/generation metadata and correspondence between source items and row cells, in addition to the existing header/schema checks. This is not an authentication boundary or a portable serialization contract for arbitrary Goose objects.

The HTTP prototype retains 256 KiB ordinary response/backend-body bounds and a separate 1 MiB Wasm response limit. Both remain subject to the existing 16 MiB aggregate output budget and absolute request deadline.

## Build and verification

```bash
python3 scripts/build-reactor.py
npm test -- --keyed-only
```

`scripts/build-keyed.py` also builds this example and native oracle independently. The [keyed report](../../results/keyed-checks.json) covers native/Wasm state equality, per-item notification, staging, generations, duplicate diagnostics, bounded reuse, unsupported syntax and Chromium/Firefox no-JS rendering, activation, edits, reordering, focus/input preservation, removal and reinsertion. The normal full regression command includes these checks.

The [design discussion](par-design-discussion.md) records the agreed progression: whole-object tracking, independently reactive keyed items, then finer field tracking. Remaining collection/store capabilities belong to B010/B013; this first slice does not implement Solid's entire `For`/store API.

Seven native state/row cases also pass ASan/UBSan via `python3 scripts/check-keyed-sanitizers.py`; see [sanitizer evidence](../../results/keyed-sanitizer-checks.json). The [33 browser/HTTP/runtime checks against the instrumented server](../../results/keyed-browser-sanitizer-checks.json) pass with clean native shutdown and no sanitizer diagnostics, as do the [30 reactor sanitizer checks](../../results/reactor-sanitizer-checks.json). Pass `build/reactor-asan` to `node tests/keyed.mjs` to repeat the instrumented-server run. LeakSanitizer is disabled in the existing environment; these runs do not establish leak-free behavior.
