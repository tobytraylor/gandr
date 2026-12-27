# Async collection rows

Status: qualified bounded client integration under B002, December27.
The synchronous row lifecycle increments remain separately checked; combining
them with async results is not yet supported.

The first integration uses existing syntax:

```gsx
fn Row(user: User) {
    signal result = load(user.id);
    return <li>
        <Loading fallback={<span>Loading…</span>}>
            <span>{result}</span>
        </Loading>
        <button onClick={() => refresh(result)}>Refresh</button>
    </li>;
}
```

Compile through `--collections --functions FUNCTIONS.gsx --support CAPABILITIES.goose`
with an explicit support namespace where needed. Ordinary synchronous collections
keep their current support-file behavior. This private async form uses the
ordinary async capability module and canonical generated task/frame packages.
It does not combine the collections and async-view publishers.

The first admitted shape is one i64 async result per row, called with its direct
integer key field. A retained key therefore retains its request and result through
reorder and unrelated prop replacement. Other row-local signals, row callbacks,
effects, nested lists, server functions and reactive argument refresh are not
part of this first integration. Root collection controls remain synchronous;
row event handlers may only call `refresh(result)` on their own async result.
Admission is bounded to 32 live rows; unsupported shapes must reject at source.

Each live generation owns a generated Program with its own canonical task scope.
Completion routing checks that scope owner, row slot/generation and dispatched
task token. Publication copies a validated result into row state during the
ordinary collection flush. Completion itself schedules publication; it does not
consume newer staged collection edits inline. Retirement closes authority before
draining CANCEL work, and storage is reused only after the canonical work queue
has drained. CONTINUE uses the existing task host and checks the Program owner.

## Per-row refresh

The existing `refresh(result)` statement queues invalidation until the normal
collection flush. Repeated requests in one checkpoint coalesce. The row keeps
its last ready content and DOM while replacement work is pending; a row without
a ready value keeps its Loading fallback. Siblings keep their own work/results.
A second refresh cancels and drains the first request before starting a new
Program scope. Late completions cannot replace the newer result. Removing or
reinserting a key invalidates the old row's refresh authority as well as its
completion tokens.

This is a statement-only re-ask using the stable key, without an awaitable return,
reactive argument refresh, row lifecycle/effect composition or broader action
transaction support. Invalid refresh targets and other row actions reject at
source. It reuses Gandr's existing task cancellation and queued publication,
consistent with the re-ask/retained-content behavior in
[Solid's refresh reference](https://docs.solidjs.com/reference/solid-js/lifecycle-actions/refresh/).

An unready result is not a zero. Async-dependent text stays empty until ready,
and must appear inside its Loading content, including reads forwarded through
pure child props. Async-dependent attributes are rejected in this shape. The
first Loading shape has one intrinsic fallback element and one intrinsic content element, inside the row's
existing root element. Compiler-owned hidden bindings toggle those elements;
they add no structural wrapper or independent JavaScript application state.
Completion with a valid zero must still replace the empty pending text.

Without an Errored boundary, unhandled task failure closes the containing
collection owner and reports the typed failure to the host without publishing an
invalid result. The task result notification is a JSON collection-row-error
packet with unhandled=true, owner, slot, generation, kind and code; normal task
status notifications do not close the host. A lexical row Errored boundary can instead handle projectable failures as
described below; nested row error composition remains open. No cancellation is rendered as a failure.

The collection bridge composes the existing task host only for modules importing
its capabilities. Synchronous clients keep their existing task-free path. The
bridge must implement boolean hidden semantics, cancellation, clock attachment
and same-checkpoint collection publication with matching Wasm/assets.

The focused `tests/async_collection_rows.py` / `.mjs` generated O2/Chromium
trace checks two pending rows, independent out-of-order completion, Loading
visibility, a valid zero, retained reorder, removal/reinsertion generation
rejection, retained-content refresh, supersession, continuation and disposal,
plus unhandled failure reporting and sibling cancellation. Negative compiles
check unsupported arguments, attributes, escaped Loading reads and invalid
refresh targets, with preserved prior output. This is a client-only profile; native frame/runtime evidence does not establish native
collection rendering, SSR, resumption or production HTTP support.

Both Goose library directories were consulted during the ownership review.
The existing Gandr task, frame, collection and browser host modules remain the
reuse choice; transport libraries and task-DAG schedulers do not provide this
reactive ownership/publication contract. Full B002 remains open beyond this
integration, including coherent refresh, independent lanes, wider lifecycle,
stream ownership, store/draft work and async mutation transactions.


## Row-scoped Errored and retry

The client integration admits one lexical `Errored fallback={Failure}` per row,
wrapping the component that owns its async result. Its named pure fallback
receives `(error: FailureInfo, reset: fn())`, with direct safe error-member text
and reset-only click handlers. The guarded component must own the async
declaration and have one intrinsic root; the boundary itself stays inside the
row intrinsic root. Fallback/content roots share the existing cached template,
with compiler-owned hidden and retry-generation bindings. Fallback/content use existing intrinsic roots;
no synthetic wrapper or independent JavaScript application model is added.

Projectable failures reuse `failure_scopes::default_projection`: generic public
messages/code zero, with private transport codes/origins excluded. The row's
fallback counts as output while unrelated Programs continue. Unsupported fatal
failures retain the unhandled-owner failure path. Retry retains the fallback
until recovery and uses both the row generation and failing attempt identity;
duplicate, superseded, recovered, removed and disposed reset authority rejects.
Reinsertion creates fresh task/error authority. Normal `refresh` remains a
row-owned event operation; it cannot bypass failed fallback reset authority.

The existing source/browser fixture checks a guarded trace and an unguarded
control with generated O2 Wasm in Chromium. It covers sibling pending/success,
retained retry, renewed failed attempts, zero recovery, stale row reset and
disposal during retry. Pure-fallback/signature guards preserve previous output.
Nested row errors, fallback escalation, general catches and SSR/resumption remain
open. Both Goose
directories and current Solid Errored guidance were revisited; canonical failure
projection, task cancellation and the collection publisher remain the reuse path.
