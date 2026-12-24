# Owned UTF-8 effect cleanup captures

The synchronous effect cleanup form accepts bounded owned UTF-8 values as
cleanup-call arguments. A cleanup registration copies the current `av::Text`
value into its per-registration slot; cleanup calls receive a validated byte
view of that snapshot. A cleanup body may read an ambient label without making
that label the effect trigger: changing the label alone updates the DOM but
does not re-register the cleanup. When the explicit trigger changes, the old
label snapshot is passed to cleanup before the new registration is acquired.
Existing scalar handles, reverse registration order, equal-trigger suppression,
DOM-before-effects ordering, owner disposal and native SSR inertness remain
unchanged.

Owned UTF-8 is supported only as an additional cleanup-call argument; the
registered scalar handle remains `i64` or `bool`. This is a bounded B008
increment, not general cleanup support. Returned cleanup
blocks, no-argument effects, `onReady`, dynamic shapes, and async/actions/
collection profiles remain unsupported. Text values retain the existing 256-byte
UTF-8 contract and reject malformed or over-capacity values through the owned
text runtime.

This is code-only rather than a standalone live preview. Proof:
`python3 tests/effect_text_cleanup.py` exercises native SSR, generated client
Wasm resume, Unicode replacement, ambient-label suppression, equal-trigger
suppression and exactly once replacement/disposal cleanup.

The owned-text cleanup argument remains a synchronous-profile capability. The
private async-view cleanup extension admits only scalar `i64`/`bool` handles
and captures; it deliberately rejects string-trigger cleanup and text cleanup
arguments.
