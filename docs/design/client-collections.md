# Experimental client collections

December 8, 2026. Implemented for B062's representative application prerequisites; this is a distinct compiler profile, not full B009/B010/B013 completion. The compiler is still Goose: [collections.goose](../../packages/compiler/collections.goose) consumes the shared GSX parser/AST, and [collections_runtime.goose](../../packages/runtime/collections/collections_runtime.goose) supplies general keyed reconciliation. The [browser bridge](../../packages/browser/collection-bridge.js) supplies mechanical DOM and random-number capabilities. It contains no table data, selection policy, application actions or ordering algorithm.

```goose
struct Row { id: i64, label: string }
fn rowKey(row: Row) -> i64 { return row.id; }
fn App() {
    signal rows: Row[>..] = [];
    return (
        <section>
            <button onClick={() => update(rows) { draft => appendRows(draft, 1000); }}>Add</button>
            <ul><For each={rows} keyed={rowKey}>{row => <li>{row.label}</li>}</For></ul>
        </section>
    );
}
```

Compile with `scripts/gsxc App.gsx --collections --support helpers.goose --out OUTPUT`. Helpers are ordinary Goose functions included in the generated compilation unit and checked by the Goose compiler. GSX record declarations generate corresponding named Goose types. This support-file mechanism is an explicit prototype build input, not a general GSX import resolver or arbitrary-module parser. `scripts/build-framework-benchmark.py` demonstrates the Wasm build and generic host packaging.

## Implemented contract

- One typed record collection source, initialized by an empty array or an ordinary synchronous helper, and one non-nested keyed `For`. Initial helper results undergo the same capacity/key validation as updates. Records contain `i64`, `bool` and bounded stored UTF-8 `string` fields. Scalar owner signals have literal integer/boolean seeds. Render expressions support bare reads, fields, collection `.len`, synchronous helper calls, arithmetic/comparisons and conditionals. Child components receive an explicit typed item prop or named row-local scalar props; they cannot implicitly capture parent signals.
- One reusable row template, regardless of row count. Runtime arrays admit actual rows up to 20,000; items do not consume the default backend's 63 page-field bits. Integer keys include zero/negative values and must be unique. Bounded hash tables provide matching/duplicate checks; a longest increasing subsequence minimizes DOM moves during reorder. A swap moves two rows and retains their identities.
- `update(rows) { draft => ... }` copies the latest queued collection, or committed collection if none is pending. Synchronous helpers mutate that draft. Three owned buffers rotate through committed/staged/scratch roles; final key/capacity validation precedes staging, avoiding a second accepted-draft copy and a commit copy. Invalid drafts are discarded, prior valid queued work is preserved, remaining event statements stop and diagnostic code `1` is exposed. This is an internal prototype diagnostic, **not typed recovery**. Valid updates clear the diagnostic.
- Scalar writes stage separately. Ordinary reads see committed values; compound assignment targets use queued values. A browser microtask commits collection/scalars before publishing bindings. Statement `flush()` and trailing `flush() { ... }` scopes explicitly publish. Nested scopes drain at their own closing boundary. A scalar `target = flush() { ... expression }` copies its final i64/bool result before publication, then queues the receiving assignment afterward; ordinary reads use the committed snapshot. Disposal and a removed row generation stop the event tail. `latest`, held async frames, event lifecycle registrations and active raw-draft borrow reentrancy remain outside this profile. Row component setup is described below. The shared write/draft semantics are unchanged; these scopes surround staged updates rather than suspending a borrowed draft. Focused proof: `tests/collection_flush_scopes.py` (executed O2 Wasm, client-only).
- Retained items compare against previous committed values; only changed text/attributes reach the host. Root signals can affect row expressions, such as selection. The compiler guards bindings with conservative dependencies; eligible scalar/key equality bindings target old/new matching rows directly. General expressions retain scans, and collection edits still scan keys/records. Unchanged key sequences skip structural reconciliation. [Refresh/copy contract](collection-refresh.md). Consecutive fresh items are serialized in document order into typed packets of at most 128 rows, each cloned from one cached static DOM template and inserted through one generic host call; runs stop at retained rows. The compiler emits element-child binding paths, so row targets require no marker queries. Keys, generations and draft/staged semantics are preserved. Retained rows still use the LIS move plan. Inserts clone the static row shape and apply decoded dynamic values using DOM APIs; removal releases the row-owned binding map; reorder preserves uncontrolled input/DOM state. Increasing generations reject stale events after slot reuse.
- Dynamic text uses direct element text content, without wrapper spans in table DOM. Static HTML text/attributes are escaped at compilation; dynamic values on fresh and retained rows use DOM text/attribute APIs. UTF-8 is decoded at the host boundary. Strings are fixed pointer-free values with a 256-byte bound; `gx_collection::text` / `concat` check capacity. Overflow is a fatal Goose assertion, not a recoverable update error. This is not a growable/general string implementation or zero-copy JavaScript strings.

## Cached row DOM protocol (B068)

The experimental collection manifest is format **4**, with `domProtocol: "cached-template-v3"` (B073 adds retained binding IDs and root/row descriptor scopes; B070 adds removal capabilities to the B068 clone protocol). Rebuild the Wasm and bridge together; earlier ABIs are not supported mix-and-match targets. Archived benchmark entries keep their matching bridge and Wasm.

At mount, Goose sends static row HTML and compiler-generated binding descriptors once. Each descriptor contains a node identifier, an element-child index path, an attribute name (empty for text), the expected tag and a row/root scope flag. The host parses once, verifies that the parsed structure matches those paths/tags, and retains the template. Retained updates send an index into this descriptor table plus the dynamic value, reusing static attribute metadata. Explicit valid HTML structure is required: browser-repaired nesting must not silently bind another node. Static text nodes do not affect element-child indices; explicit child component expansion contributes its compiled structure.

Each fresh batch contains a little-endian u32 count, followed by records with a u32 slot, a positive signed i64 generation, and one u32 byte length plus raw UTF-8 bytes for every compiled dynamic binding. The row count is bounded to 128; value bytes are bounded by available Wasm memory and the compiled record/expression limits, not a new universal byte budget. Generation values are read as BigInt to avoid JavaScript number truncation. No application records or Rust ABI are interpreted in JavaScript, and no JSON parser is included in Wasm; the static descriptor JSON is read once by the host.

The host checks the entire packet for truncation, invalid count, duplicate/live slots and trailing data before changing DOM or ownership maps. It then clones the static row, resolves paths to direct DOM references, applies values and inserts one fragment. Packet memory is borrowed only during the synchronous import, with no Wasm re-entry; no view is retained across calls or asynchronous work. Root bindings still use their existing mount indexing. Retained rows keep their node references and the normal LIS/move/update plan.

The 128-row grouping is retained from B067. Event delegation, staged writes, authority, stale-generation rejection and disposal behavior are unchanged. This is a client collection optimization, not collection SSR/resumption or general async lowering.

## Bookkeeping refinement (B076)

Validation clears a power-of-two scratch prefix sized for at most 50% occupancy; expansion/shrinkage always clears the current window. Scratch and committed index tables use i32 indices (the 20,000-row bound fits), reducing their combined storage by 512 KiB. Reconciliation matches against the already-valid committed index before changing any slots, and rebuilds it only after membership changes. Validation never modifies that index. Retained slot snapshots now bulk-copy on collection commits without a whole-record equality guard: profiling found that comparison more expensive than copying. Scalar-only refreshes still skip these copies; DOM writes remain changed-value only. [Profiling, correctness and timing evidence](collection-bookkeeping.md).

## Bulk removal (B070)

The [removal contract and experiment](collection-removal.md) describe the new generation/count guard for full clears and per-identity partial batches. All membership work remains in Goose. The host uses a whole-parent clear only for a parent that held solely the list boundary at mount; static siblings use a bounded owned range. Retained row state, root bindings and the existing insertion boundary survive. The source language is unchanged; the complete run and focused rechecks validate the measured clear benefit and document nonuniform results.

## Deliberate limits

This is **client-only rendering**: no native HTML renderer, snapshot/resumption, SSR handoff, row tasks, nested lists or arbitrary dynamic mounting. The default backend remains available for its bounded resumable/local-state demonstrations; this profile does not replace that evidence or remove its bounds.

## Row-local signals — B002

Static row components may declare i64/bool signals. `signal count = untrack(user.start)`
seeds an independent writable value once per row generation; `signal doubled = count * 2`
is a read-only memo. Pure scalar operators and direct scalar record-prop reads are
supported. Tracked prop reads refresh a memo when the retained record changes;
an untracked seed keeps its local value. Helpers, async calls and context remain
rejected in signal initializers.

Queued source writes commit after collection reconciliation and before memo/DOM
publication. Compound targets read the queued value while explicit RHS reads stay
committed. Each static component call site has distinct local fields, with at most
63 fields per row template. Keyed reorder and same-key prop replacement retain
local state; removal clears it and reinsertion seeds a fresh generation. Stale
row events cannot write into a replacement. The existing slot/generation and
cached-template host protocol are reused without a new browser ABI.

Named local i64/bool values can pass through explicit readonly scalar props,
including another forwarding component. A child memo tracks the original local
field; it does not create a copied source. Prop assignments and derived writes
remain rejected. These are static component expansions within one keyed row's
lifetime, with no additional task or async owner. Call-site computed expressions,
implicit parent capture and general render props are still unsupported.

The source-backed [RowState.gsx](../../examples/reactivity/RowState.gsx) and
`tests/row_state.py` exercise the actual O2 Wasm client with a packet-decoding
host. This is client-only evidence, without native SSR or a browser-engine claim.
The zero-local generated client remains byte-identical to the prior emitter.
Awesome Goose and Goose Index supplied no compatible reactive ownership adapter;
this increment extends the existing collection Plan and staged-write machinery.

Row effects use the existing syntax, for example
`effect(doubled) { value => print(value); }`. The trigger must name a local
i64/bool source or memo. The body contains one synchronous `helper(value)` or
`print(value)` call, or helper-handle/cleanup pairs:

```gsx
effect(doubled) { value =>
    let subscription = subscribe(value);
    cleanup(subscription) { handle => unsubscribe(handle, value); }
}
```

Handles default to i64; annotate bool handles explicitly. Setup helpers receive
up to four scalar arguments. Cleanup receives the handle and up to four copied
i64/bool arguments. Captures use their setup snapshot, including on removal
after props have changed. At most 63 static effects and 63 cleanup registrations
belong to a template. Cleanup pairs release in reverse registration order before
rerun, before removed-row reconciliation and on disposal. Flags clear before
calling helpers; disposal during acquisition also releases the returned handle.
Whole-collection cleanup, borrowed/text captures and async cleanup remain rejected.

Effects run in row order after all row and root DOM bindings have published. They run
once for a fresh generation and then only when the trigger value changes;
reorder and unchanged values preserve the existing effect state. Removal and
disposal suppress later runs. The same focused test checks exact effect values,
complete row binding snapshots, cleanup ordering, copied values, balanced handles
and reentrant disposal. The source helper is a synchronous trace adapter, not a
browser subscription implementation. Existing controls without row lifecycle
sites retain identical generated code.

Component-level `onSettled` is available for these synchronous row children:

```gsx
signal setupRuns = 0;
signal seen = -1;
onSettled() {
    setupRuns += 1;
    seen = setupRuns;
}
```

Setup runs once per fresh generation after DOM and ordinary effects. All ready
setup callbacks read the committed snapshot and stage scalar writes; a
nonrecursive continuation publishes them before `flush()` returns. Here the
final values are `setupRuns == 1` and `seen == 0`. Retained keys do not rerun
setup, reinsertion starts fresh, and disposal clears pending callbacks. There
are at most 16 static sites per template, stored dynamically per row rather than
limiting the collection to 16 rows. Empty setup bodies also compile without
requiring local signal fields.

Component setup may also acquire scalar handles with the existing effect
cleanup syntax:

```gsx
onSettled() {
    let subscription = subscribe(count);
    cleanup(subscription) { handle => unsubscribe(handle, count); }
}
```

Each cleanup retains its handle and copied i64/bool arguments from the committed
setup snapshot. Handles default to i64; annotate bool handles explicitly. At
most 63 setup cleanup pairs are compiled per template, with up to four scalar
helper arguments. Retained keys do not reacquire. Removal/disposal releases
pairs in reverse acquisition order before effect cleanup and host removal.
Cleanup is disarmed before calling its helper. If acquisition disposes the owner,
the newly returned handle is released immediately and the remaining setup body
stops. Registration state is transient and generation-qualified.

Other setup statements assign only writable row-local i64/bool signals. Arbitrary
helper calls, borrowed/text captures, escaping function returns, updates and
explicit flush are rejected. Event lifecycle bodies support scalar assignments and nested lifecycle registrations;
they do not own cleanup pairs. Row events may also register `onFlush` and
`onSettled` with those scalar assignment bodies. Registrations retain global
call order across rows. Each `onFlush` callback publishes its own update after
DOM/effects; settled callbacks read one committed snapshot and publish their
writes together before the drain returns. Neither phase uses another host turn.

A row lifecycle callback may register another `onFlush` or `onSettled` callback.
Nested settled callbacks share the current settled snapshot; their writes join
that continuation. Flush callbacks registered during settlement run after the
continuation publishes, each as its own update. All nested sites count toward
the 16-site template limit. Before a callback writes or acquires resources, it
reserves capacity for its direct child registrations. Overflow reports diagnostic
2, skips that callback body and continues draining earlier registrations. The
reservation also prevents synchronous helper reentry from consuming the promised
slots. Nested callbacks are unowned one-shot work and cannot acquire setup
cleanup handles. Removal/disposal cancels them by the same generation checks.

Named local `fn change() { ... }` callbacks may group these actions in a row.
Calls expand under that component's declared scalar locals and explicit props;
they are not escaping function values. Nested calls and repeated calls retain
ordinary staged writes and distinct lifecycle registrations. Event preflight
counts the expanded actions before any write. Component setup may call a local
function too, while retaining its protected-phase rules. Recursion rejects at
the call token; expansion allows at most 32 call levels and 4096 actions.
Synchronous rows also accept one `i64` or `bool` parameter with a void result.
The argument is evaluated once at invocation and remains that committed value
across an inline flush. Parameters are read-only. Typed callback bodies cannot
contain collection updates or lifecycle registrations; async rows and component
setup retain zero-argument callbacks. Return values and root collection callbacks
remain unsupported.

There are at most 16 compiled lifecycle sites per template and 16 pending
registrations per row generation, including initial setup. An event that would
exceed this capacity rejects before any event writes or registrations, reports
diagnostic 2, and retains earlier queued work. Removed-generation entries are
skipped; reinsertion cannot inherit them. Root collection setup and async-row readiness remain open. `tests/row_state.py`
checks setup and event ordering, cross-row FIFO, settled reads, atomic capacity
rejection and generation/disposal cancellation in one executed O2 trace.

Draft bodies support simple synchronous Goose statements/helper calls through limited lexical capture. Nested update, `flush`, suspension and nonlocal return inside a draft are rejected. General capture/alias analysis, helper-hidden mutation restrictions, rollback of external side effects, typed recovery and agreed `return … from` behavior remain unimplemented. Support files are ordinary Goose and must respect owner-controlled mutation; this profile does not prove arbitrary helpers pure or prevent access to generated globals. Prefer helpers receiving only the supplied draft. These prototype escape hatches are not a final language contract.

Derived root signals, setup `let`, arbitrary children/render props, standalone closures, general imports, dynamic URLs, mixed expression/text content in one element and events beyond clicks/input are unsupported. Unsupported shapes should produce compiler errors instead of silently changing semantics. Goose supplies final helper/expression type checking.

## Browser-persistent application extension (December 10)

The [ToDo project](../../examples/apps/todo/README.md) exercises synchronous
initial loading, delegated `onInput`, and one synchronous whole-collection
effect: `effect(tasks) { value => saveTasks(value); }`. The effect runs once for
initial state and after DOM publication when record values change; filter-only
changes and semantically unchanged records do not invoke it. This is not general
effect lowering, async effects or effect cleanup. Helpers receive a borrowed
read-only collection when observing it.

The optional [browser capability module](../../packages/browser/collection-capabilities.js)
provides bounded UTF-8 input reads/writes and local storage. It is supplied
explicitly to the generic bridge; existing collection applications need not
import it. Application validation, storage format and task limits remain in
ordinary Goose helpers. Input events retain the same slot/generation checks as
clicks. Changing an input's dynamic `value` updates its DOM property only when
different, preserving retained row identity and normal typing.

`node tests/todo.mjs` supplies 19 native-host/Chromium/Firefox application checks,
including Unicode, CRUD/filtering, persistence, invalid saved data and storage
failures. `node tests/todo_capabilities.mjs` verifies bounded host operations.
This remains client-only, without database persistence, collection SSR,
cross-tab synchronization or general forms/store compatibility.

## Evidence and commands

`python3 scripts/build-framework-benchmark.py` compiles [the standard table](../../tests/fixtures/collections/table/App.gsx) and [ordinary helpers](../../tests/fixtures/collections/table/data.goose). With the pinned server on port 5591, `npm run test:collections` checks Chrome/Firefox. It also compiles [an independent schema/component](../../packages/runtime/collections/Checks.gsx) with zero/negative keys and Unicode/HTML-sensitive text. [Fifty-four checks](../../results/collections-checks.json) cover 10,000 rows, partial edits, minimal swaps, selection, stale generations, staging, disposal, explicit props, input identity, invalid-draft atomicity and fresh batches before/between/after retained rows with order, escaping and uncontrolled input identity preserved. Additional cached-template checks cover one-time parsing, marker-free rows, paths through static text/elements, boolean attribute updates and malformed-packet atomicity. This is browser/Wasm evidence; native sanitizer evidence for this profile is not claimed.

Separate upstream keyed and CPU trace checks are retained in [benchmark runs](../../results/framework-benchmark/runs). Performance includes the generated application, general runtime and bridge.

Performance investigation and before/after evidence: [collection-performance.md](collection-performance.md). Diagnostic host profiling is separate from the upstream measurements.

## Async rows with reactive member arguments

`--collections --functions FUNCTIONS.gsx --support CAPABILITIES.goose` now
connects one private async `fn(i64) -> i64` result to each keyed row generation.
Its argument is one direct i64 item member; the key can be a different field.
Retained keys keep requests while the argument is unchanged. Argument changes
cancel superseded work and publish new props/results as one row snapshot. The first shape supports 32 live rows and intrinsic Loading
fallback/content elements. Pending text stays empty, including when the eventual
valid result is zero. Row `refresh(result)` retains ready content while replacement
work runs, coalesces queued refreshes and cancels superseded requests.
Removal/disposal drains cancellation before reuse and rejects late completions.
A lexical Errored boundary handles projectable row failures with safe
FailureInfo and generation/attempt-checked retry while siblings continue.
Without it, unhandled failure closes the containing collection owner and reports
to the host. Nested row errors and fallback escalation remain open.

This uses the existing generated task Programs, task bridge and collection
publisher. Scalar locals/memos, async-derived effects and synchronous scalar
helper cleanup now compose with async rows. Dependent memos wait for a valid
result, and component setup waits for the first successful row publication.
Named void row callbacks and event onFlush/onSettled also compose with pending
work, with generation-checked queues and readiness-gated settled reads. Wider
owned captures remain open. This profile does not provide shared mutation
transactions, nested lists, native rendering or SSR/resumption.
See [the contract](async-collection-rows.md),
[the actual source](../../examples/async_rows/Rows.gsx) and
`tests/async_collection_rows.py` for the focused O2/Chromium trace.

## Selected records in synchronous collections — December 28

A nonempty initial helper can seed a runtime collection used by
`signal selectedUser = users[selectedIndex]`. The selected record is an owned,
read-only copy; direct `i64`, `bool` and bounded string field projections remain
reactive. Text uses the existing owned 256-byte collection string and compares
live UTF-8 contents through `same_text`. The source
list and writable integer index conservatively determine invalidation. Root
projections update before dependent row bindings in the same publication.

An invalid index assignment or draft that removes the selected position rejects
before replacing earlier queued work. Initial unavailable selections fail before
host mounting. This reuses collection diagnostic 1 and the existing three-buffer
transaction. It does not add mutable lenses, stable-key selection, async
collection projection, native collection rendering or SSR/resumption.
`tests/collection_selected_projection.py` executes the O2 client and verifies
selection, readonly/type diagnostics and retained generated output.

Selected record/scalar values can be forwarded through pure component props,
including renamed props and a second forwarding level. They retain the root
projection and its previous-value snapshot. Reading rendered fields stays live;
writing those props rejects. Integer/boolean row-local memos track root selection
changes through these props. The compiler refreshes root projections before row
memos and conservatively invalidates dependent rows; `untrack(...)` remains an
independent seed. Text row locals and general cross-owner subscription tracking
remain outside this slice. Calling a known value
as a getter, such as `selectedName()`, reports source-located `GANDR-R001` before
Goose/Wasm generation; use the bare value.
