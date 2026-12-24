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
directly inside another conditional contributes its selected mask. Unary
expressions and eager arithmetic/comparison operators preserve and combine
active masks for safe scalar operands. Logical operators use short-circuit
masks in the bounded synchronous scalar path: the left dependency is always
included and the RHS dependency is selected only when the left value takes that
path. Member/index expressions and opaque helper/resource calls retain their
conservative union.
The mask-specific guard also retains the conservative union for any expression
containing `untrack(...)` or a live `prop`/`context` read. Active masks run later
while settling, outside the original expression evaluation; reevaluating an
untracked or live incoming value there can choose a different branch without
having a dependency edge for that choice. This prevents stale selection while
preserving the ordinary value and schema dependency union. Opaque calls and
resources remain conservative as well, so mask evaluation never invokes an
operation a second time. Existing supported markup/conditional cases remain
accepted.
Async-view lowering also retains its existing conservative dependency behavior;
this increment is for synchronous scalar memos only.

The focused [logical mask proof](../../tests/logical_conditional_memo.py) and its
executed Wasm companion qualify this bounded behavior. The existing mask-safety
predicate must pass, so calls/resources, `untrack(...)`, and live prop/context
values stay on the conservative path. The proof covers nested RHS expressions,
division-by-zero avoidance, opaque helper calls, SSR state/HTML, queued
publication and disposal. This does not claim general graph tracking or a
performance result.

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
Both Goose library directories were rechecked on December 23. No dependency was
added: the listed caller-driven task planner is not a compiler dependency
tracker, and its source/license fetch was unavailable in this pass, so no
compatibility claim is made. The implementation reuses the existing Gandr AST
predicate, masks, selected-branch dispatch and canonical task ownership.

The wrapped-expression regression proof is qualified in the focused B006 lane:
[wrapped_conditional_memo.py](../../tests/wrapped_conditional_memo.py) and
[wrapped_conditional_memo.mjs](../../tests/wrapped_conditional_memo.mjs) cover
unary and eager scalar wrappers plus an opaque selector-call counter. Sequential
regression logs are under `build/dec23-release/B006/regressions/` and the
untracked-selector regression batch. The batch retains the existing native/Wasm
proofs and makes no general-graph or measured-performance claim.

## Untracked selectors and incoming values

The focused [untracked selector example](../../examples/reactivity/UntrackedConditionalMemo.gsx)
qualifies the conservative path. Initially, `untrack(flag) ? left : right`
selects left 10. Changing flag alone leaves the memo at 10; changing left must
then evaluate the expression using the current flag, producing right 20. The
old active-mask test instead reread flag before deciding whether to evaluate,
incorrectly skipping that left update. Live prop and inherited-context reads
can hide the same untracked expression or an opaque helper call.

The mask-only guard now retains the full dependency union for those cases.
It deliberately also retains the union for otherwise safe prop/context
conditionals; a more precise optimization would need additional provenance.
Shared callback/action expression checks retain their previous behavior.
[The native/O2 Wasm proof](../../tests/untracked_conditional_memo.py) and
[generated-client companion](../../tests/untracked_conditional_memo.mjs) check
eight observations with exact values, eight memo evaluation counters and eight
SSR-seeded DOM text bindings. Two forwarding levels, inherited context, opaque
helper-call counts, queued publication and disposal are included. This adds no
runtime graph, authoring API, Value layout or wire format.
