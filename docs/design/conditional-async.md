# Selected-branch async signal dependencies

B184 is a bounded B006 slice using the existing ternary and signal syntax. The
actual authoring source is [App.gsx](../../examples/branch_dependencies/App.gsx),
with its defined async functions and ordinary Goose capability adapter alongside.
The compiler and generated application semantics remain Goose.

A source-based boolean expression selects one of two defined async calls of the
same result type. Only its selected arguments are evaluated and only that call
starts. Runtime invalidation tracks selector inputs plus the active arguments,
while the manifest's conservative potential dependencies still include both
branches. Compiler-known templates and runtime selection suffice for this slice;
it is not a generic graph interpreter.

The owner preserves its current pending frame when an inactive source changes.
That edit joins the retained writes and publishes with the selected result. A
selected input or selector change retires the old exclusive task; cancellation
work drains before program reuse. Generation-checked completion prevents a late
result from publishing. Explicit refresh targets the current selection. Completed
SSR state resumes without refetch; changing selection later starts fresh work,
with no implicit branch cache or shared-task ownership contract.

The supported scope is one static component with independent conditional async
signals (the browser profile retains its eight-signal cap), without
Loading/Errored/Reveal or dynamic children. Selectors may use synchronous source
signals and memo chains whose dependencies resolve to synchronous sources.
Branch arguments must depend only on source signals or constants; memo/async
arguments, async-dependent selectors, nested ternaries,
mixed synchronous branches and general dynamic graphs remain unsupported. Both
branches must call defined async functions, with their existing argument/result
bounds. This is separate from eager independently declared async values: ignoring
such a value is not cancellation authority over its producer.

Unsupported branch arguments report the function, one-based argument number
and offending derived/async dependency at the authored argument expression.
The existing `tests/b006_memo_selector.py` retains native/executed-Wasm selector
coverage and checks those rejections against an unchanged generated baseline.
This improves feedback without admitting additional argument dependencies.

The schema includes selected-branch-async-v1. Native and Wasm must match. Existing
nonconditional owner generation retains its prior path. The selected profile's
flush preserves the current owned frame, rather than rebuilding it from the
previously published state on an inactive edit.

Run python3 tests/branch_dependencies.py for six shared native/Wasm scenarios,
three actual Wasm-client host observations and two focused compiler guards.
The live tests/branch_dependencies_browser.mjs harness supplies Chromium/Firefox
SSR, request/DOM behavior, exact Source tabs and Learn publication evidence. Its
canonical v2 profile is branch-dependencies. No broad edge matrix or full suite
is claimed; B150/B002 retain the listed hardening/held-frame follow-ups.

## Independent selections — December17

[Independent.gsx](../../examples/branch_dependencies/Independent.gsx) exercises
two selections: price and stock. The single-component conditional owner now
generates field-mapped retirement masks, preserving an unrelated pending task
and its original completion ticket when one selector changes. Failure/disposal
still retires the full owned scope. This removes a global retirement assumption;
it does not replace the task runtime or change public authoring syntax.

`tests/independent_branches.py` executes five native and matching Wasm scenarios:
selected-only starts, inactive edits, pending sibling retention, simultaneous
selector changes with rejected old tickets, and no-refetch restoration. The
separate browser harness resumes the actual completed native image and holds
real requests in Chromium/Firefox before checking cancellation and coherent DOM
publication. It writes six observations under `build/independent-branches`.
No dynamic child/boundary graph, shared-task cache or broader async-view parity
is claimed. The existing nonconditional owner path is unchanged.
