# Bounded child task ownership — B007

December23 internal runtime increment, qualified with native/Wasm and focused
ASan/UBSan checks for the flat registry and nested mounts. The nested-mount
extension is qualified within the same bounded internal contract. This connects existing
component lifetime handles to canonical B003 tasks. It does not enable dynamic
GSX `For`, renderer replacement, effect cleanup or streaming child output.

## Reused foundations

`component_owners.goose` uses `component_scopes::Tree` and its existing
identity/slot/generation `Handle`. One externally owned `async_tasks::Scope`
supplies all task nodes, typed stores, result validation and host commands.
There is no child-specific task scheduler, work queue or copy of task results.

The qualified registry reserves one root and between one and 32 flat child
slots. The nested extension may reparent a fully reclaimed slot under a live
parent handle, while retaining the same 32-slot bound; this is not allocation
of arbitrary nested components. A single 32-entry binding table follows the canonical task
slot numbers and records each full task token and owning child handle. Thus the
registry's metadata does not multiply the task scope's fixed result storage by
the child count.

The registry, scope and stores have one mutable event-loop owner. Do not fork
live registries or task scopes into independently mutable copies. Read-only
test snapshots do not establish another owner. This registry is runtime state,
not a pending-work SSR/resumption image.

Both Awesome Goose and Goose Index were checked before selecting this increment.
The listed `goose-task` package describes caller-driven graph/FIFO planning,
which does not provide Gandr's component authority or typed task token contract.
Its source fetch was unavailable, so source, compiler and license compatibility
are unverified and no dependency is added. Adapt the existing Gandr lifetime and
task implementations rather than introducing a second executor. B054 output
handles now carry generations and support explicit bottom-up reclamation; see
[the output contract](region-runtime.md). This removes the append-only allocation
constraint. The bounded transaction described below connects task and output
membership internally; integration with general dynamic GSX children remains
separate work.

## Membership and authority

`registry(scope, capacity)` binds metadata to exactly that scope identity.
`mount(registry, scope, key)` activates a reserved child slot and renews its
existing component generation. The nested internal form accepts an optional
fourth `parent` handle; the all-zero tree/slot/generation sentinel retains the
flat root default, while an empty invalid handle (`slot == -1`) is rejected.
Explicit parents must be live, same-tree and same-generation, and cannot be
retiring. Duplicate integer keys are scoped to the parent. `find` looks up a live
key; mounting an already live key is not a second attachment or a
reconciliation operation.

Every operation checks scope identity. Admission and publication also require
an active scope and a live component handle. Old generations, handles from
another registry and handles belonging to another task scope are rejected.
The registry root can retire all of its children; it is not a child task target.
Retirement still cancels registered tasks before publication authority is
reused. A nested parent is held until every blocked descendant is drained and
releasable; the nested reclaim path propagates descendant blocking through the
existing `Tree.parent` chain.

The optional parent on `find` selects a live parent lifetime, including the
explicit `root(registry)` handle. Without a parent it returns only a globally
unique live match; ambiguous nested keys fail closed. `mount` still treats its
zero parent sentinel as the root. Stale and foreign explicit parent handles
reject, and same-parent retiring keys remain unavailable until reclaim. The
focused dynamic-task-child trace checks two sibling parents with equal child
keys and retirement/remount of only one subtree.

`start<T>` validates child authority, delegates admission to canonical
`async_tasks::start<T>`, then records the admitted full token. Failed task or
child admission leaves existing children and task bindings intact. Completion,
rejection, deadlines and reads continue to use B003 directly. A retained result
can be published only while its child handle is still accepted.

## Removal, draining and reuse

Removal has three distinct steps:

1. Retire the child handle before cancelling its registered pending tasks.
2. Process the canonical host command queue, including exact-token cancellations.
3. Reclaim terminal, unpinned task references and release the retired child slot.

`reclaim` requires an empty canonical command queue. A host must process the
commands it takes before calling reclamation; queue inspection cannot prove
that an external operation honoured cancellation. Late callbacks still fail
canonical task identity/state/generation checks after reuse.

A join can pin a terminal task, so cancellation alone does not permit reuse.
The child remains retiring until its references can be released. A later mount
of the same key starts a fresh component generation, and a reused task slot
gets its normal B003 generation. Neither component nor task generations wrap.

Typed stores remain owned by their external scope. Explicit typed `release<T>`
clears the matching store cell to its seed; automatic terminal-reference
reclamation releases task metadata and leaves typed cell storage owned by the
store until replacement or store teardown. This is bounded by the existing
32-cell store contract, not arbitrary resource destructor support.

Retiring the registry root closes further mounting and cancels only registered
child tasks. Other tasks in the same scope are not implicitly owned by this
registry. Canonical task queue overflow still has B003's fail-closed scope
behaviour. Disposing the external scope also revokes every child; a replacement
scope needs a new registry.

## Scope of the proof

The qualified source-backed native/Wasm proof covers a removed loading child,
independent sibling completion, exact-token cancellation, refusal to reuse
before draining, fresh component/task generations, parent retirement, join
pinning, capacity failure, foreign handles/stores/scopes, zero deadlines and
repeated bounded reuse. The focused proof and canonical task regression have
passed, including 32 tasks owned by one child, rejection of the 33rd without
registry mutation, queued-start suppression and complete task-slot reclamation.
Ten additional eight-cycle Wasm runs retain the warmed memory size. The
standalone native application has identical output under ASan/UBSan; leak
sanitizer is disabled for this environment, so this is not a leak-free claim.

Source: [DynamicTaskChildren.goose](../../examples/ownership/DynamicTaskChildren.goose),
[native/Wasm harness](../../tests/dynamic_task_children.py) and
[Wasm runner](../../tests/dynamic_task_children.mjs). The code-only
[source viewer](/learn/examples/dynamic-task-children) publishes that same file.
Qualification is under `build/dec23-release/B007/`.

The optional nested-parent extension is qualified under
`build/dec23-release/B007/nested-stage/`. It adds no
GSX syntax, `For` behavior, output API, effect cleanup, scheduler, or value ABI.

This internal API is not an additional GSX authoring model. General nested
membership, dynamic DOM output, shared-task consumer ownership, subscriptions,
effect/resource cleanup and pending SSR handoff remain B007/B010/B011 work.


## Atomic keyed membership foundation — December27

`packages/runtime/output/keyed_membership.goose` connects the registry to
generation-qualified output and canonical typed tasks. This internal module
is a compiler integration seam, not new GSX syntax. `empty(seed)` plus one-shot
`init(membership, seed, capacity)` reserves a parent and 1–31 possible rows; the
output runtime's 32-slot bound includes that parent.

`commit(membership, revision, keys, requests)` validates integer keys and
caller-supplied requests aligned with them. Retained keys keep component,
output and task identities through reorder. This seam tracks one initial
`Task<T>` per row; supplied requests initialize inserted keys, while retained
keys do not restart a task merely because their request entry changes.
Compiler-owned reactive refresh and multi-task child frames remain separate.
Removed rows revoke authority and
queue cancellation. New rows must fit alongside retiring rows: retirement
does not make a slot immediately reusable. A failed draft leaves the entire
published scope, typed store, registry, output and membership unchanged.

The transaction prepares in persistent private scratch, with no host dispatch
or callbacks, then installs once on success. This avoids large by-value
activation-stack copies in Wasm. The scratch state is not an independent
executor, result store or published snapshot; it must never be serviced by a
host. One mutable event-loop owner consumes only the live canonical work queue.

`reap` is separate and conservative: cancellation commands must be processed,
output ranges detached and renderer readers released. All retired outputs and
task pins must be reclaimable before any paired slots are released. `dispose`
revokes the container and leaves canonical scope cancellation drainable. Old
component/output generations and task tickets cannot affect a replacement.
Initial output EOF preserves parent lifetime authority.

`complete(membership, capturedRow, value)` is the host completion entry. It checks
the live parent/output, exact child generation, output handle and typed task
ticket before resolving. Keep the captured row from request admission; looking
up a key again could address a replacement. Removed, foreign, duplicate and
disposed completions reject without replacing a live result. This is one initial
typed task per runtime row, not compiled GSX child async-function frames.

The real source trace is [KeyedMembership.goose](../../examples/ownership/KeyedMembership.goose),
run by `tests/keyed_membership.py` in native and executed O2 Wasm. It includes
partial candidate admission rollback, paired generation renewal and disposal.
This does not yet connect runtime-sized GSX rows, dynamic effects/subscriptions,
child async-function frames or SSR images. Those remain full B002 dependencies.
Both Goose library directories were consulted; existing Gandr task/output
primitives remain the reuse choice, with no second scheduler or package added.

## Parent-qualified membership transaction — December 28

The renderer-neutral keyed membership seam now has an internal
`commit_nested(...)` path. Its parent vector is topological: `-1` selects the
membership root and every other entry names an earlier row in the same
candidate. Inserted rows mount their component and output handles under that
parent. Retention matches the exact parent lifetime and key. Moving a key to another
parent retires the old identity and admits a fresh one, subject to capacity;
a retained row never changes its parent in place. Parent removal retires the subtree,
while captured child authorities continue to reject late completions.

Keys are scoped to their parent. Unqualified `row`/`active` lookup rejects
ambiguous keys; an explicit live parent handle selects one sibling namespace.
The focused trace includes equal child keys under different parents, a real
zero-valued parent key, reader-pinned bottom-up reclaim and fresh generations.
This remains a bounded internal contract with one initial typed task per row.
It does not itself admit nested GSX `For`, dynamic component factories or
collection SSR/resumption.
The focused native/O2 proof is `NestedKeyedMembership.goose`, run alongside
`tests/keyed_membership.py`; the flat membership contract remains unchanged.
