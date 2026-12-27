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
slots. The staged extension may reparent a fully reclaimed slot under a live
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
constraint, but a transaction connecting task and output membership is still
required before admitting dynamic GSX children.

## Membership and authority

`registry(scope, capacity)` binds metadata to exactly that scope identity.
`mount(registry, scope, key)` activates a reserved child slot and renews its
existing component generation. The staged internal form accepts an optional
fourth `parent` handle; the all-zero tree/slot/generation sentinel retains the
flat root default, while an empty invalid handle (`slot == -1`) is rejected.
Explicit parents must be live, same-tree and same-generation, and cannot be
retiring. Duplicate integer keys remain registry-global. `find` looks up a live
key; mounting an already live key is not a second attachment or a
reconciliation operation.

Every operation checks scope identity. Admission and publication also require
an active scope and a live component handle. Old generations, handles from
another registry and handles belonging to another task scope are rejected.
The registry root can retire all of its children; it is not a child task target.
Retirement still cancels registered tasks before publication authority is
reused. A nested parent is held until every blocked descendant is drained and
releasable; the staged reclaim path propagates descendant blocking through the
existing `Tree.parent` chain.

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
