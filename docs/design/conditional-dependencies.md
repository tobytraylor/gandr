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
