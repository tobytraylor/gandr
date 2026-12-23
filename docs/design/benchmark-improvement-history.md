# Completed compiler, build and native improvements

This page records the bounded implementation history shown on the benchmark and
optimization pages. These entries are engineering improvements with focused
correctness or build evidence; they are not a claim that every workload became
faster, and they do not replace the saved framework benchmark runs.

## B061 — Native preconnection admission

The native transport now expires a silent preconnection before it can consume
an application request slot. The request deadline starts when request bytes
arrive and is not extended by later partial headers. This is robustness and
resource-boundary work, not a throughput result. The source contract is
[`server-architecture.md`](server-architecture.md#execution-model); the checked
validation scope is in its [build and validation section](server-architecture.md#build-and-validation),
with reactor, sanitizer and browser receipts retained in the burndown entry.

## B230 — Selected-entry build checking

The external-project checker honors the selected `build.goose` entry instead of
assuming `src/App.gsx`. It checks alternate paths, missing defaults and invalid
selected sources without replacing previously valid native/Wasm outputs on
failure. The implementation is part of the [incremental build contract](incremental-builds.md#compiler-bootstrap-coordination);
the focused source-backed proof is `tests/gandr_selected_entry.py`.

## B232 — Content-verified static search reuse

The static search builder reuses an index only when its rendered content,
builder/query/tool inputs and artifacts still match. It preserves unchanged
timestamps, rebuilds changed or removed content, and rejects missing or
corrupted markers. The search boundary is described in
[`build-integrations.md`](build-integrations.md#initial-search-behavior), and
the cache proof is `extensions/search/tests/cache.py`.

## B237 — Right-sized async frames

Generated async programs derive bounded frame and value storage from their
lowered call graph rather than paying every generic maximum for each job. The
historical layout comparison is recorded in
[`async-frame-layout.md`](async-frame-layout.md); its native/Wasm and browser
checks are retained under `build/async-core-batch`. This is a measured layout
and copy reduction, not a promise of a current application speedup or a larger
supported capacity.

## B240 — Bulk HTML escaping and output assembly

The compiler and emitted output helpers copy runs of unchanged HTML bytes in
bulk while retaining separate text and attribute escaping rules. The focused
implementation contract is [`text-processing.md`](text-processing.md#implemented-bulk-span-slice--december16),
with static-emission boundaries in [`static-html-emission.md`](static-html-emission.md#verification).
The checks establish byte-equivalent output; no independent throughput gain is
claimed here. Later B244 measurement work remains separate.
