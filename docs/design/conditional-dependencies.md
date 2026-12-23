# Selected dependencies in synchronous memos

Gandr's synchronous derived signals keep a conservative dependency union for
schema validation and downstream propagation, while the generated memo settle
path can also carry an active dependency mask. For a conditional expression,
the mask always includes the condition and then selects the mask of the branch
that is currently active:

    fn App() {
        signal useLeft = true;
        signal left = 10;
        signal right = 20;
        signal selected = useLeft ? left : right;
        return (<p>{selected}</p>);
    }

When useLeft is true, a write to right still commits the source but does not
recompute selected. Switching the condition publishes the memo and changes
the active mask; subsequent writes to right then invalidate it. This is an
optimization of invalidation, not a change to value semantics: the memo still
retains the union of useLeft, left, and right for schema and downstream
purposes.

The lowering is recursive for conditional expressions. A conditional nested
directly inside another conditional contributes its selected mask. Operators,
unary/member/index expressions and opaque helper calls currently retain their
conservative union instead of propagating an inner active mask; this is an
intentional safe fallback rather than a new rejection. Existing supported
markup/conditional cases remain accepted. Async-view lowering also retains its
existing conservative dependency behavior; this increment is for synchronous
scalar memos only.

Generated active masks are explicitly `u64` at their boundary with the dirty
bitmap. This matters for nested conditionals whose values are owned strings:
Goose otherwise infers numeric literals and `if` expressions as `i64`, even
though the surrounding generated settle function uses `dirty: u64`. The
compiler casts mask leaves and conditional tests to `u64` without changing the
ordinary `Value.deps` metadata or the conservative dependency union. The
focused [conditional string mask proof](../../tests/conditional_string_mask.py)
compiles and exercises branch updates natively, then compiles the same client
to Wasm.

The source-backed example is
[ConditionalMemo.gsx](../../examples/reactivity/ConditionalMemo.gsx). The
focused native proof in
[tests/conditional_memo.py](../../tests/conditional_memo.py) checks dirty
publication masks as well as the selected value, and compiles the generated
client to Wasm. It demonstrates that an inactive edit publishes only its
source bit, while an active edit publishes the memo bit.

This is an incremental graph optimization. Dynamic component ownership,
general runtime graph mutation, async branch ownership, and field-level store
tracking remain separate work.

## Synchronous memo selectors in async branches

The bounded async-view branch form also accepts a boolean memo whose dependency
closure contains only synchronous source signals and other synchronous memos.
For example, `MemoSelector.gsx` derives `useLeft` from `mode > 0` before selecting
between `loadLeft` and `loadRight`. A source write that changes the memo now
invalidates the selected async job; an edit to the inactive branch input does
not restart the active job. Native and executed-Wasm evidence is in
`tests/b006_memo_selector.py` and `.mjs`.

This remains a static dependency mask, not a runtime-sized graph. The selector
closure is limited to synchronous source/memo fields; async signals,
branch-owned values and collections are not represented by this path. The
existing direct-source selector path is unchanged.

The existing admission gate still requires one static owner with no UI boundaries.
Both Goose library directories were rechecked. No dependency was added: the
listed caller-driven task planner is not a compiler dependency tracker, and its
source/license fetch was unavailable in this pass, so no compatibility claim is
made. The implementation reuses existing Gandr masks, selected-branch dispatch
and canonical task ownership.
