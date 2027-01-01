# Read-only selected-record projection

The bounded B013 slice supports an existing-syntax, read-only projection from
a record list:

```gsx
signal selectedIndex = 0;
signal selectedUser = users[selectedIndex];
```

The selected value is an owned record value, not a stable-key lens or writable
alias. The proof covers valid indices `0` and `1`, nested `city` and `active`
fields, selection changes, list reorder, an owner-controlled indexed draft
update, and list replacement. Invalidation conservatively includes the whole
list and selected index; it does not claim a general dependency graph.

The source-backed proof is
[`SelectedRecordProjection.gsx`](../../examples/records/SelectedRecordProjection.gsx),
with `python3 tests/selected_record_projection.py`. It writes actual native
`State[1]` frames, validates every checkpoint, restores the unmodified
generated client from that frame, and exercises the same trace in Wasm. The
trace is Denver/false → Austin/true → Denver/false → Boulder/false →
Boulder/false, including disposal and late-event rejection.

Write authority remains with `users`. Assigning to `selectedUser` and calling
`update(selectedUser)` are rejected. A direct member assignment through the
selected expression is rejected by the existing direct-member assignment
grammar; this is a syntax guard, not a general field-write authority rule. No
stable-key reattachment, mutable alias, dynamic graph, or
browser-engine conformance is claimed.

Implementation reuses existing index lowering, owned record representation and
conservative invalidation. Awesome Goose and Goose Index were reviewed; no
compatible projection/ownership library was adopted.

## Runtime collection profile

The synchronous `--collections` profile now supports the same read-only
`selectedUser = users[selectedIndex]` shape for its declared collection, plus
direct integer, boolean and bounded UTF-8 string field projections. The initial collection comes from a
nonempty helper. Index changes and collection drafts validate selection bounds
before taking over the staged transaction; a rejected edit retains earlier
valid queued work. Initial invalid selection fails before host mounting.

[`CollectionSelectedProjection.gsx`](../../examples/reactivity/CollectionSelectedProjection.gsx)
and `tests/collection_selected_projection.py` cover actual O2 execution and
readonly/type rejection with output preservation. This profile remains
client-only; the native/resumable default profile above is separate. It does
not add a general store graph, writable aliases or async-row projections.

## Named-source bounds in the default profile — December 28

For the whole-record memo shape above or a direct field memo such as
`signal selectedId = users[selectedIndex].id`, named writable list/index sources
in a static synchronous component tree carry a bounds guard. Nested record
fields and a selected text field's `.len` retain it too. Assignments and list
drafts validate the queued selection before staging. A rejected edit preserves
earlier valid queued writes.
A callback can flush a valid selection and then reject an invalid tail write
without undoing that publication. Saved frames with an invalid selected index
fail validation before browser host writes. The schema records this bounds
contract, and the generated client uses the existing list diagnostic.

The same focused native/O2 fixture covers these cases and recovery. Lifecycle
callbacks cannot mutate a guarded source/index in this slice. Literal or complex
index expressions, keyed/dynamic owners, async/action/stream profiles and general
recovery policies remain outside this addition.

The default profile also carries guards through eager unary/binary operators,
record/list constructors and imported helper arguments. Multiple indexed reads
in one expression register every named source/index pair once. Inline text,
property/class bindings and direct effect triggers activate the same guards.
This is compiler metadata, not a new runtime graph, store or State copy. The
guard contract is recorded by the `selected-bounds-v2` schema marker.

Indices must still be named writable integer sources. The focused native/O2
control uses independent indices for field paths, both eager operands, inline
bindings, a helper argument and an effect trigger. An `untrack(users[index])`
seed keeps its snapshot when the index later changes.

## Guarded selections in lazy expressions

A writable boolean signal can guard a direct record-list member read in a
ternary arm or on the right of `&&` or `||`. The inactive read leaves its index
unconstrained. A write that would activate an out-of-bounds read is rejected
before it is staged. An eager read of the same list and index still imposes
its bounds.

The native and executed O2 fixture covers both ternary arms, both short-circuit
operators, a direct event, a named callback and the assignment result of
`flush()`. An invalid write preserves previously queued or published work.
An active invalid frame is rejected before resumption. A list literal, index
literal and boolean literal that prove an invalid active read are rejected at
the authored index during compilation. A selector or helper is never rerun
solely to perform a bounds check.

Computed indices, compound or nested lazy reads, nonliteral initial-state
recovery and dynamic owners remain open. The same guarded read works in an
ordinary document. See [GuardedRecordSelection.gsx](../../examples/records/GuardedRecordSelection.gsx)
and its [code-only example group](/learn/examples/selected-record-projection).

The December28 continuation rechecked [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index); no compatible GSX
expression/bounds adapter was identified. Reuse Gandr's existing candidate
admission and frame validation rather than adding a dependency or recovery API.

Pure component props may forward the runtime collection projection without
changing its owner, including renamed scalar/text props. The compiler retains
the root previous-value snapshot across forwarding levels. Text comparisons
reuse `gx_collection::same_text` and the existing 256-byte owned representation.
Tracked integer/boolean row-local memos recompute when a root selection changes,
including reads through readonly forwarding props. Root projections refresh
before row memos, DOM bindings and effects. Invalidation conservatively compares
the root projections; this does not introduce a general subscription graph.
`untrack(...)` still creates an independent seed, and text row locals remain
outside this slice.
Known values used as callable getters now get `GANDR-R001` at the authored call.
