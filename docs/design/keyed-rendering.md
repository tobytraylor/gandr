# Keyed rendering: first implementation

The default resumable backend described here retains its bounded layout. The newer [experimental client collection profile](client-collections.md) emits one reusable template for runtime-sized rows and stored strings, but does not provide this backend's resumption. It has its own bounded row
state/lifecycle contract. Its separate evidence is used by [the framework benchmark](framework-benchmark.md).

December 8, 2026. This is the bounded record/collection slice of B009/B010, not full stores, general component ownership or GSX async lowering. Compiler and application state remain Goose; the browser bridge provides mechanical DOM range operations.

The integer/boolean baseline is [KeyedUsers.gsx](../../examples/reactivity/examples/KeyedUsers.gsx); [NamedUsers.gsx](../../examples/reactivity/NamedUsers.gsx) covers owned-text fields, and [KeyedTextKeys.gsx](../../examples/reactivity/KeyedTextKeys.gsx) covers bounded UTF-8 key fields. After the complete reactor build, visit [/solid/examples/keyed](http://localhost:5575/solid/examples/keyed).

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

Records contain `i64`, `bool`, bounded owned UTF-8 `string`, and previously declared nominal fieldless enum fields, with every field initialized exactly once in a literal. Enum fields are ordinary non-key row data: their validated ordinal participates in whole-record comparison and retained-row copies. Record values can be stored in signals, passed through typed read-only GSX props, read with field syntax, and replaced as whole values. Arrays contain one record type; literals infer that type. Collection reads support `.len` and bounds-checked indexing. An empty literal is supported when assigning to an existing typed collection source. String bytes participate in whole-record comparison and are copied into retained row state; this is not field-level dependency tracking.

`For` requires a named source collection, an explicit `keyed` selector, and exactly one named child block. The bounded selector subset is `fn name(item: Record) -> i64 { return item.field; }` or `fn name(item: Record) -> string { return item.field; }`, plus the qualified pure computed integer subset in [computed keyed keys](computed-keyed-keys.md): integer literals, direct `i64` fields, unary `-`, and eager `+`, `-`, `*`, with a depth-64 AST bound. Calls, captures, conditionals, logical operators, indexes, division/modulo and
text arithmetic remain rejected; integer paths through owned nested records
are supported by the computed-key subset. Record types must precede use. Inline selectors and general helpers remain unsupported.

The child block receives a live, read-only item binding. Passing it to a component preserves its item dependency. A changed record invalidates readers of that item as a whole. It does not notify sibling item bindings merely because a replacement collection was supplied. Components retain their setup state, including local signals and `untrack` seeds, while their key is retained.

Static default components may also receive a readonly list alias with a
`users: User[>..]` parameter. Pass the named owner source or an existing readonly
list prop: `<Users users={users} />`. Forwarding through static children preserves
the source dependency and owner, so a child `For` reconciles the parent's list
and keeps keyed state through edits and reorder. The annotation does not raise
the default eight-row bound. Children cannot assign the prop, update it as a
draft, capture a list expression, or create another writable owner. Readonly forwarding also works within synchronous keyed rows. Async, actions,
stream-output and experimental collection list props remain unsupported. The computed-key fixture forwards its list through two static
components and exercises the same native/Wasm trace and readonly rejection.

Collection owners update a source by assigning a new record array. This follows the scalar staged-write contract: ordinary RHS reads see committed values, source writes stage, and a flush commits/reconciles before DOM updates and effects. Source record fields and collection methods are not writable through this slice: `users[0].age++`, direct `push`/`remove` calls and writable aliases remain unsupported. Use the
bounded `update(users) { draft => ... }` form described in
[store updates](store-updates.md). Direct field-update sugar discussed in the design notes is not implemented.

## Identity and lifecycle

Keys are scoped to one `For`. Same key and new data update the existing item cell. Reorder retains row nodes, local state and live props. Removal detaches the row and deactivates its bindings/events/effects. Reinsertion creates fresh local state and a new generation even if storage is reused. Integer keys are signed 64-bit values; text keys use validated owned UTF-8 bytes and live-byte equality, not JavaScript object identities, pointers or memory addresses.

The generated `group_key` diagnostic accessor remains `i64` for compatibility with integer-key pages. Calling it for a text-key group asserts and fails closed; text-key proofs inspect the framed state and DOM instead of adding a second public accessor.

The generated model performs reconciliation, compares full records and owns scope generations. The host bridge receives placement/removal operations; it does not compute keys, retain application signal values or evaluate formulas. DOM templates delimit row ranges, allowing multiple sibling nodes per child. The bridge uses browser state-preserving moves where available, with input-focus/selection restoration as fallback.

Row events carry the generation in which their DOM was created. The model checks it before staging, and checks again after an explicit flush in a row handler. An old event cannot mutate a newly mounted row in the same slot. Plain unscoped event dispatch does not authorize row events.

There are no async producers, child timers, cleanup callbacks or task captures in this slice. Their cancellation/cleanup must be integrated with B003/B004/B007/B054 before claiming general owned async rows. Deactivation here covers the implemented synchronous state/binding/event/print-effect subset.

Duplicate keys in a staged edit report diagnostic code `1` and restore the event's previous pending writes, keeping the committed collection intact. A preceding explicit flush remains published. Initial malformed input and invalid resumed images are separately rejected. The diagnostic export is a prototype capability; an authored error boundary/diagnostic UI is not implemented.

## Bounds and implementation limits

- Flat pages have eight item slots per `For`; the two-level nested slice below has two slots per list. The page-wide limit of 63 stored fields includes row slots and local state. Capacity is a prototype bound, not a permanent language rule.
- Sibling lists and the bounded two-level nested slice below are supported; deeper and runtime-sized resumable nesting remain unsupported. References, array-valued record fields, async collections, derived/filter/sort collections and index bindings remain unsupported. Owned nested records may supply integer key paths through the bounded computed-key subset. Bounded string fields and direct bounded UTF-8 key fields are supported; arbitrary key expressions and reference values are not.
- The compiler specializes row bodies into bounded slots. This validates live keyed behavior but grows code and reserves all slot state. It is not a general dynamic-template allocator. The initial example measured 347,189 bytes raw / 41,990 bytes gzip, with an 816-byte pointer-free native/Wasm state image. The preview serves raw Wasm; numbers must be refreshed after compiler changes.
- Replacing a whole collection still scans its bounded records to match keys and compare values. Selective subscriber notification does not imply constant-time reconciliation or property-level tracking. Arrays used outside `For` retain coarse root dependencies.
- Snapshot validation checks record booleans, collection bounds, duplicate keys, active slot/order/generation metadata and correspondence between source items and row cells, in addition to the existing header/schema checks. This is not an authentication boundary or a portable serialization contract for arbitrary Goose objects.

The HTTP prototype retains 256 KiB ordinary response/backend-body bounds and a separate 1 MiB Wasm response limit. Both remain subject to the existing 16 MiB aggregate output budget and absolute request deadline.

## Empty-list fallback

`<For each={users} keyed={userKey} fallback={<li>No users yet</li>}>`
accepts one static intrinsic fallback element. Its nested content and attributes
are literal HTML: component calls, reactive expressions, handlers and authored
root `hidden` are rejected. The fallback has no child state, effects or browser
handles; normal compiler-owned boolean `hidden` publication follows the
committed collection length. It is an empty state, distinct from an async
Loading boundary. There is no synthetic wrapper or separate host protocol.

The fallback's authored tree is bounded to depth 256, 4096 nodes and 256 KiB of
literal tag/attribute/text bytes. It remains present while hidden, so it must not
be used for mounting stateful children. `tests/computed_keyed_keys.py` exercises
native HTML and generated-client Wasm visibility across clear/reset, plus
source-located rejection with preserved generated output.

## Build and verification

```bash
python3 scripts/build-reactor.py
npm test -- --keyed-only
```

`scripts/build-keyed.py` also builds this example and native oracle independently. The [keyed report](../../results/keyed-checks.json) covers native/Wasm state equality, per-item notification, staging, generations, duplicate diagnostics, bounded reuse, unsupported syntax and Chromium/Firefox no-JS rendering, activation, edits, reordering, focus/input preservation, removal and reinsertion. The normal full regression command includes these checks.

The bounded UTF-8-key evidence is [keyed_text_keys.py](../../tests/keyed_text_keys.py), [keyed_text_keys.mjs](../../tests/keyed_text_keys.mjs), and the real [Chromium/Firefox harness](../../tests/keyed_text_keys_browser.mjs). Together they cover native/Wasm resume, Unicode-key reorder identity, fresh generations after key replacement, duplicate rejection, corrupt-frame rejection and retained DOM/local state in both browsers.

The [design discussion](par-design-discussion.md) records the agreed progression: whole-object tracking, independently reactive keyed items, then finer field tracking. Remaining collection/store capabilities belong to B010/B013; this first slice does not implement Solid's entire `For`/store API.

The renderer-neutral ownership foundation also accepts an internal
parent-qualified membership transaction. Parent indices are explicit and
topologically ordered, retained rows cannot be silently reparented, and
subtree retirement preserves generation-safe late-event rejection. This is a
runtime ownership seam for B007/B010, not nested GSX `For` syntax or a claim
that the runtime library alone completes default GSX nested rendering.

Seven native state/row cases also pass ASan/UBSan via `python3 scripts/check-keyed-sanitizers.py`; see [sanitizer evidence](../../results/keyed-sanitizer-checks.json). The [33 browser/HTTP/runtime checks against the instrumented server](../../results/keyed-browser-sanitizer-checks.json) pass with clean native shutdown and no sanitizer diagnostics, as do the [30 reactor sanitizer checks](../../results/reactor-sanitizer-checks.json). Pass `build/reactor-asan` to `node tests/keyed.mjs` to repeat the instrumented-server run. LeakSanitizer is disabled in the existing environment; these runs do not establish leak-free behavior.

## Two-level keyed ownership — December 28

`NestedKeyed.gsx` qualifies a synchronous default slice: two rows per nested
list, two levels and sixteen physical groups at most, within the unchanged
63-field page budget. Flat pages keep their eight-slot layout. The compiler
specializes an inner group for each parent slot and records its parent owner
and generation in the schema. Named readonly list props preserve the original
source owner through static component calls inside a row.

Reconciliation runs parent-first. Parent retirement clears child membership;
remount preserves generation counters and allocates fresh child generations.
Native HTML includes nested rows. Client parent insertion emits inner anchors,
then places children once. DOM removals run child-first and placements
parent-first, so a parent cannot detach anchors still needed by child cleanup.
Source capacity and keys validate before slot mutation, and resumed images
validate parent-qualified metadata and unused slots.

The focused native SSR/O2 Chromium trace checks independent equal child keys,
parent/child reorder, local state and uncontrolled input retention, child and
parent remount, stale events, capacity rejection and generation-scoped focus
handlers. It does not qualify dynamic factories, array-valued record fields,
cross-keyed-owner callbacks, async nesting or runtime-sized SSR.
