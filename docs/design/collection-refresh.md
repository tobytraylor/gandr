# Collection refresh and copy reduction

December 9, 2026; B072–B074. Toby authorized the remaining three collection performance investigations after B070, plus short descriptions on the performance page (B071). All application behavior remains in the Goose compiler/runtime. The standard benchmark GSX and Goose data helpers are unchanged.

## Selective dependencies — B072

The compiler derives conservative binding dependencies from the shared expression AST. Retained row bindings compare rendered values only when their inputs may have changed. Dependencies include both arms of a conditional, so switching branches observes the current values. Helper calls and expressions that cannot be narrowed keep the general scan.

Scalar-only refreshes skip the list when no row binding depends on that scalar. A binding that tests an integer scalar against the declared row key (`==` or `!=`, optionally choosing between two literals) can look up the old and new matching identities directly. The compiler recognizes this expression shape without a public selector API or table-specific JavaScript. General comparisons, variable conditional outputs and opaque helpers retain scanning. Collection edits still scan their keys/records; this is not a general dynamic dependency graph or field-level store API.

The committed key index is separate from draft-validation scratch. Rejected drafts cannot corrupt scalar lookup. Reconciliation keeps the key-to-slot mapping through pure reorders and rebuilds the committed index after membership changes. If another binding requires a general scan, key-equality bindings participate in that scan with the same dependency guards.

## Cached retained-update metadata — B073

The template registration now includes root and row descriptors, each with a target node, element-child path, attribute name, expected tag and owner scope. The generic bridge retains this metadata once. Retained updates send a binding ID and dynamic UTF-8 value; they no longer transfer and decode static attribute names on every update. Wrong root/row owners and unknown IDs are rejected before mutation.

The experimental client manifest is format **4**, `cached-template-v3`. Its insertion values retain B068's bounded format, and B070's removal guards are unchanged. Wasm and bridge must be rebuilt together; archived entries retain their original matched files. Root binding maps survive bulk clear. This does not eliminate dynamic text decoding or JavaScript string allocation.

## Reduced copying — B074

Three independently owned Goose buffers rotate through committed, staged and scratch roles. Draft initialization still copies the latest queued collection (or committed collection) into scratch, preserving isolation. After validation, staging rotates integer role IDs instead of copying the accepted draft again. Commit rotates roles instead of copying the entire pending collection. Invalid drafts leave the committed and prior staged buffers intact. This uses ordinary Goose references within synchronous scopes, not unsafe pointer swapping or new language ownership rules.

Draft source reads use a read-only committed view, even when successive drafts compose queued edits. Borrowed row references avoid temporary whole-record copies during binding evaluation. At this milestone, retained slot snapshots copied only when collection data changed and the record differed. B076 subsequently removed the whole-record comparison after profiling showed it cost more than bulk copying; see [the bookkeeping refinement](collection-bookkeeping.md). If the committed key sequence is unchanged, refresh bypasses hash reconstruction/LIS reconciliation; it still compares keys and relevant record values. Reorders, insertions, removals and rekeys use the normal reconciliation path.

The buffers retain their high-water capacity for reuse. Committed/staged collections retain the existing 20,000-row admission limit, and strings remain fixed 256-byte values. As before, arbitrary synchronous helpers can allocate a larger scratch draft before final validation; this is not a bound on their temporary allocations. This is a copy/throughput optimization, not evidence of reduced peak memory or a general string representation change. Generated internal globals are not a stable support-library API; synchronous helpers should receive their data explicitly.

## Validation and measurement

[54 collection browser checks](../../results/collections-checks.json) pass in Chrome and Firefox. Added coverage includes zero/negative/missing keys, reversed inequality, batched scalar writes, invalid drafts followed by key lookup, branch changes, general predicates, helper-call fallback, rekeying, collection-length dependencies, cached metadata owner rejection, successive queued drafts with committed reads, and repeated accepted/rejected buffer reuse. The repeated fixture reaches a stable Wasm memory high-water mark after warmup; that is not a general leak-free claim. All earlier identity, minimal move, staging, static-sibling and malformed-packet cases remain covered. Eleven compiler CLI checks also pass.

Variant snapshots under [results/collection-refresh/variants](../../results/collection-refresh/variants) preserve the built entry, generated/compiler/runtime sources and hashes for the selective, metadata, buffer and reorder-index stages. Profiles under [results/collection-profiles](../../results/collection-profiles) are instrumented, unthrottled event/commit diagnostics, excluding paint. Their short durations and shared workload limit inference. The first selective diagnostic overlapped correctness browsers and is exploratory only; later diagnostic sessions ran after those browsers finished.

The initial six-framework run `20261209T084730Z-3a72d678` and final run `20261209T090313Z-4d338aa2` each passed all six keyed gates and all 54 case/build measurements (three samples per case, plus the upstream extra selection samples). The final run supplies the website matrix. Both are labeled shared development workload; earlier quiet runs stay separate. The completed archived comparisons below are separate experiments. Keep every complete run as a distinct group; never replace individual table cells with faster samples from another run.

## Initial matched result and reorder correction

Seven-sample archived comparison [`20261209T085816Z-b335cea7`](../../results/framework-benchmark/runs/20261209T085816Z-b335cea7/manifest.json) passed both keyed gates and all eight selected case/build results. It used B070 and the first combined refresh build in the same upstream invocation. [Exact medians and provenance](../../results/collection-refresh/comparison.json).

| Case | Before total / script | Initial refresh total / script |
| --- | ---: | ---: |
| Update 10th | 26.7 / 3.9 ms | 27.1 / 3.9 ms |
| Select row | 6.0 / 1.3 ms | 5.3 / 0.7 ms |
| Swap rows | 28.7 / 2.5 ms | 29.4 / 3.3 ms |
| Append 1k | 54.8 / 10.3 ms | 55.0 / 10.6 ms |

Selection improved, but the other totals were unchanged or higher. The extra swap script time prompted a review of index maintenance: a pure reorder preserves exactly the old key-to-slot mapping, so rebuilding that index after reconciliation was unnecessary. The final runtime preserves it for reorders; membership changes still rebuild it. The index already constructed for old-key matching remains valid. The added post-swap selection test verifies that this shortcut preserves lookup semantics.

The initial measurements remain unchanged. The final matrix and reorder/selection recheck are recorded below. Shared workload, upstream ordering rather than randomized interleaving, and lack of CPU/power isolation limit conclusions. The individual metadata/copy changes have structural benefits; these samples do not establish separate timing wins for each.

## Final verification

The final six-framework matrix is [`20261209T090313Z-4d338aa2`](../../results/framework-benchmark/runs/20261209T090313Z-4d338aa2/manifest.json), all 54 measurements passed. It includes the reorder-index correction. Its source hashes and rebuilt renderer bytes match the current files.

The first final recheck, `20261209T091410Z-a182a739`, was interrupted by an execution-environment restart before finalization. Its checkpoint, one completed result and other artifacts are retained as failed. No success was inferred and no partial samples were merged into a later run. The retry owned and cleaned up its benchmark server.

Final seven-sample matched retry [`20261209T194241Z-e3c6dd27`](../../results/framework-benchmark/runs/20261209T194241Z-e3c6dd27/manifest.json) passed both keyed gates and all four selected case/build results. Selection includes the upstream ten extra samples per build. Both exact archived renderers were measured in this one invocation after the restart. [Data and provenance](../../results/collection-refresh/reorder-comparison.json).

| Case | B070 total / script | Final refresh total / script |
| --- | ---: | ---: |
| Select row | 6.5 / 1.1 ms | 5.6 / 0.7 ms |
| Swap rows | 29.8 / 3.1 ms | 30.8 / 3.0 ms |

Selection total decreased about **14%**, with script about **36% lower**. The earlier matched selection result also improved. Swap script no longer shows the initial increase, but total remains about **3% higher**, with paint medians 24.7→25.5 ms. This is not proof of a universal swap improvement or absence of regressions. Update/append were essentially unchanged in the initial matched experiment. Metadata caching and buffer rotation have verified structural benefits, but no separate timing win is established for either. These are shared-workload headless samples with no CPU/power isolation and no randomized interleaving.

## Build and delivery

[Five warm component builds](../../results/collection-refresh/build-times.json) have median **14.5 ms GSX** and **8.6 ms Wasm**, approximately **23 ms combined**, with the compiler executable already built. This is not a cold whole-project build, isolated compile comparison or Rust comparison.

| Changed asset | B070 raw / gzip | Final refresh raw / gzip |
| --- | ---: | ---: |
| Wasm | 116,308 / 32,981 bytes | 115,216 / 32,247 bytes |
| Generic collection bridge | 12,155 / 3,625 bytes | 12,310 / 3,706 bytes |

Combined changed-asset gzip size decreases by **653 bytes**. Unchanged vendor assets remain part of total delivery. The application source and authoring syntax are unchanged.

The remaining investigations are broader dirty-row tracking for arbitrary drafts, validation/reconciliation costs, dynamic string processing and memory/startup/delivery measurements. They remain under B063 and the existing language backlog; this pass does not implement general stores, dynamic dependency graphs or arbitrary helper-write instrumentation.

December 9 follow-up: [B078](collection-dirty.md) now implements commit-time semantic row discovery for arbitrary synchronous drafts, with a reusable dirty-position list. It still scans to discover changes; it does not instrument writes. Correctness verification is separate from the paused browser performance comparison.

## Website publication

All ten optimization descriptions are authored in `website/routes/performance.gsx`. The local performance page selects the final complete six-framework matrix, while archived comparisons and the interrupted attempt remain separate in history. Fourteen publication checks and 35 site checks pass. The archive grew beyond the prototype 256 KiB HTML response cap during publication: typed HTML now has a separate 1 MiB bound, while backend/event/plain response limits and the 16 MiB aggregate output budget are preserved. Site response rejection produces a short error instead of a request deadline. B075 records bounded history pagination for future pickup. This site-shell change does not alter the measured collection renderer.

## Cumulative orientation

The original pre-optimization six-framework run `20261209T034829Z-a11ae3be` and final full run `20261209T090313Z-4d338aa2` use identical benchmark application/helper source hashes. Their Goose total medians were:

| Case | Original | Latest full run | Less time |
| --- | ---: | ---: | ---: |
| Create 1k | 85.9 ms | 49.8 ms | 42.0% |
| Create 10k | 1,628.2 ms | 526.8 ms | 67.6% |
| Append 1k | 96.1 ms | 57.3 ms | 40.4% |
| Clear 1k | 47.1 ms | 17.5 ms | 62.8% |

These are orientation across distinct shared-machine runs, not a controlled estimate of cumulative causal improvement or a merged comparison group. Use the separate matched experiments for narrower evidence: B070 quiet clear 21.6→16.3 ms, final selection 6.5→5.6 ms. Most of the creation/append improvement came from batching and cached templates; the newest metadata/copy changes do not establish separate timing wins.
