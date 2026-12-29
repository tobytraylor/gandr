# Computed integer keys in bounded keyed lists

This is a bounded B010 extension to the existing named key-function syntax.
The focused native/generated-client Wasm proof is qualified. It adds no new
authoring form or dynamic ownership runtime.

```gsx
struct User { id: i64, score: i64, name: string }
fn userKey(user: User) -> i64 { return user.id * 10 + 1; }
```

The admitted computed expression contains integer literals, `i64` record
fields (including paths through nested owned records), unary `-`, and eager
`+`, `-`, or `*` operators. For example, `row.identity.group * 100 +
row.identity.rank` uses the existing named key-function syntax. Every path
starts at that function's item parameter; each intermediate member must be a
declared record and the leaf must be `i64`. The AST walk is
bounded to depth 64. Calls, captures, resources, conditionals, logical
operators, indexing, division, modulo, and text arithmetic are
rejected. Existing direct integer and bounded-text field selectors remain
unchanged.

The compiler lowers the expression once into a typed key helper. The helper is
used consistently for duplicate detection, reconciliation and the existing
`group_key` accessor. Duplicate updates remain transactional; a duplicate
computed key rejects the whole staged update. Rows retain their generation and
local state when the computed key is unchanged, even if another record field
changes. A changed computed key creates a fresh generation under the existing
eight-slot keyed-list bound.

Arithmetic follows ordinary Goose scalar semantics: debug builds may trap on
integer overflow while release arithmetic wraps. This slice adds no checked
overflow guarantee, new state fields, task ownership, nested lists or dynamic
template allocation.

For computed selectors, the manifest keeps `keyField` empty and supplies a
`keyExpression` description of the lowered expression. Direct-field selectors
retain their existing metadata. This is additive compiler metadata; the state
and event ABI are unchanged.

[ComputedKeys.gsx](../../examples/reactivity/ComputedKeys.gsx) is the canonical
source. `tests/computed_keyed_keys.py` and `.mjs` verify native and actual
generated Wasm: nested-record negative/composite keys, local-state retention across reorder,
different operands with an equal key, fresh generations and stale-event
rejection, distinct-record collisions, and typed invalid-frame rejection
before any host callback. Rejected expressions have exact source-located
diagnostics and preserve the prior generated output tree. Existing direct
integer and text-key native/Wasm regressions pass. This proof uses a minimal
host, not full browser engines. The separate two-level nested proof is described
in [keyed rendering](keyed-rendering.md); general nesting and runtime-sized
resumable ownership remain open.

The same source demonstrates the optional static `For` empty fallback. Clearing
the list reveals its intrinsic fallback element; resetting hides it and gives
rows fresh generations. Native HTML and the generated client's boolean
attribute writes are checked alongside the existing key trace.

The implementation reuses Gandr's existing expression lowering and keyed
reconciliation. The Awesome Goose and Goose Index reviews found no compatible
keyed compiler/lowering library to adopt; no dependency was added.
