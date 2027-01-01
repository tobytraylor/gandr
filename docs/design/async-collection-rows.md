# Async collection rows

Status: qualified bounded client integration under B002, December27.
Scalar row state/effects and the first successful-content setup now share
the async collection publisher. The existing generated O2/Chromium fixture
checks this bounded composition alongside argument/error/refresh behavior.

The first integration uses existing syntax:

```gsx
fn Row(user: User) {
    signal result = load(user.input);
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

The admitted shape is one i64 async result per keyed row, called with one direct
i64 item member. The key and request argument may be different fields. Reorder
and unrelated prop replacement retain requests; changing the argument restarts
that row. Other row-local signals, callbacks, effects, nested lists and server
functions remain outside this integration. Argument arithmetic/helper calls are
rejected; put the computation in the called async function instead.
Root collection controls remain synchronous;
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

This is a statement-only re-ask using the current committed argument, without an
awaitable return or broader action transaction support. Row handlers also admit
independent scalar local assignments; async-dependent assignments reject at
source. It reuses Gandr's existing task cancellation and queued publication,
consistent with the re-ask/retained-content behavior in
[Solid's refresh reference](https://docs.solidjs.com/reference/solid-js/lifecycle-actions/refresh/).

## Changing arguments and coherent row output

Each Program owns its captured i64 argument. A changed member cancels/drains the
superseded scope before starting replacement work. The row keeps an owned
published record alongside its result; rendering and row reads use that
snapshot, while ordinary root/draft reads keep using the committed source.
The existing three source-buffer roles and transactional draft rejection remain
unchanged.

The row's new props and result publish together on success, including an equal
numeric result. A handled failure publishes new props with safe failure output;
an old result for a different argument is not marked ready. Unrelated props may
still publish while the argument is unchanged. Newer queued arguments supersede
an old candidate before it can flash. Published cell caches advance even when
no new source write accompanies async completion. Sibling Programs stay
independent, including requests with the same URL.

This is per-row coherent replacement for one direct i64 argument, not shared
cross-row mutation transactions, arbitrary dependency expressions or full store
propagation. Those remain explicit B002 closure work.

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
trace checks two pending rows, direct-member argument replacement, coherent
props/result snapshots, independent out-of-order completion, Loading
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
integration, including shared transaction lanes, wider lifecycle, stream
ownership, store/draft work and async mutation transactions.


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

## Row state, async-derived effects and successful-content setup

Async rows retain i64/bool source signals and pure scalar memos. They use the
same queued-write/committed-read rules as synchronous rows. Independent effects
can run while the row request is pending. Tracked memos derived from the async
result wait for a valid published result; their dependencies also propagate
through readonly scalar props and further memos. An unready result never becomes
a visible zero or an effect invocation. Async-dependent text must still stay
inside Loading content.

Published result changes invalidate dependent memos before DOM publication.
While refresh retains valid content, independent local edits can recompute
against that retained result. Equal committed triggers suppress repeated effect
applies. Reorder and argument replacement retain local state for the current
key generation; reinsertion initializes new state.

Effects may print or call ordinary synchronous helpers from the same named
`--support` module used by task capabilities. Existing cleanup pairs own
scalar i64/bool handles and copy scalar arguments. A changed valid trigger
releases its previous registration before acquiring another. Pending refreshes
and handled failures retain registrations; removal, disposal and unhandled
owner failure close them exactly once. Disposal closes publication before
calling helpers, including when disposal happens during acquisition. This
reuses the synchronous row cleanup state and async support namespace; no new
host API or serialized-state format is introduced.

Component `onSettled() { ... }` setup waits for that row's first successful
async publication. It runs once per key generation, after DOM and effects, and
can read the committed result. Scalar writes join the same flush continuation
with settled prewrite reads. First-pending and handled-failure output do not run
successful-content setup. Recovery can run a previously unrun setup; refresh of
an initialized row does not register it again. Existing scalar setup cleanup
pairs bind to the key generation. Removal and disposal invalidate queued hooks.
This is the successful-content setup slice, not general settlement through
nested error/fallback owners.

An untracked async seed such as `signal seed = untrack(result)` remains rejected:
it has neither an immediately available first value nor a tracked derivation.
Wider owned captures and asynchronous cleanup remain open. Synchronous row
support is unchanged.

The focused fixture is `tests/async_collection_rows.py` / `.mjs`; the neighboring
synchronous row-state trace checks the reused publisher. Both Goose directories
were revisited. Their task planners and transport libraries do not replace
compiler-owned reactive publication. The existing row-local state, effect
emitter, scalar cleanup and generation-qualified lifecycle queues remain the
reuse choice. Solid onSettled guidance informs one-shot setup, settled prewrite
reads and continuation writes. Full B002 remains partial.

The Chromium fixture can also [replay a saved timeline](../contributing/development.md#replay-the-async-row-regression)
on a fresh client with a virtual browser clock and controlled HTTP responses.
Its first trace rejects an old response after key reuse, then distinguishes
accepting the fresh response from publishing its value after a continuation.
The browser proof also varies the stale delivery point across reinsertion,
acceptance and publication. This covers four concrete schedules for the
compiled async-row profile.

## Event lifecycle and named row callbacks

Named void zero-argument row functions may group independent scalar writes,
`refresh(result)`, plain `flush()` and lifecycle registrations. Expansion reuses
the existing cycle/depth/action-budget checks. Immediate event writes and
`onFlush` bodies may not read an async result; use `onSettled` for a ready read.
Returned flush scopes and row collection-draft updates remain rejected in this
async profile.

`onFlush` runs as a separate update after current publication, including during
first-pending work. `onSettled` waits for its row's pending work; data-reading
callbacks require a successful published result. Initial successful-content
setup reserves its queue entry at mount and waits for success. Settled entries
retain registration order within each row; a blocked row does not prevent a
ready sibling from settling. Callback writes publish in the same flush's
continuation with committed prewrite reads.

Each generation permits 16 pending registrations, including held setup. Event
preflight reserves the whole registration count before source writes; overflow
rejects that event without consuming earlier valid work. Removal/reinsertion
drops old-generation callbacks and disposal clears waiting callbacks. These
rules reuse the existing FIFO queues, row generations and async publisher. They
do not establish broader lexical error-owner settlement or a general dynamic
reactive graph.

The focused existing Chromium trace covers early flush work, delayed settled
reads, sibling progress, capacity rejection/recovery and stale held callbacks
across reinsertion. The source guard rejects async reads in onFlush with a
source location and preserved generated output.
