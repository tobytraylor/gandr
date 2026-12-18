# General collection dirty-row refresh

December 9, 2026; B078. Implemented and adopted after correctness checks and quiet Goose-only comparisons. Toby lifted the performance pause when the machine became idle. The complete six-framework matrix remains unchanged.

## What changed

The Goose collection emitter generates `same_row` from every field in the declared record schema. Integers and booleans compare directly; strings use `gx_collection::same_text`, comparing length and live UTF-8 bytes rather than all 256 bytes of fixed storage. This avoids B076's expensive whole-record/padding comparison.

After an accepted draft commits, unchanged key order permits a discovery scan against the retained slot snapshots. Changed positions enter a reusable, deduplicated list. Refresh walks those positions, compares affected bindings and copies their snapshots. Untouched rows avoid the retained-binding traversal and snapshot copy. Repeated writes and several accepted drafts before a flush compare the final committed result against the last rendered snapshot; net-zero changes produce no dirty row.

This is **commit-time change discovery**, not instrumentation of Goose writes. Ordinary synchronous helpers, nested calls, borrowed references and whole-record assignment continue to work without manual notification calls or new authoring syntax. Arbitrary subsets are supported: there is no stride, index-list or benchmark-specific predicate in the compiler/runtime.

## Conservative paths

- Key order or membership changes use the existing reconciliation/LIS, insertion and removal path, refreshing retained rows as before.
- Changed scalar inputs can affect otherwise clean rows, so combined data/scalar commits use a conservative full refresh. Scalar-only eligible key equality keeps B072's old/new-key lookup path.
- Opaque binding expressions retain conservative scanning. An opaque **draft helper** alone does not force it: comparing the resulting records safely discovers those edits. No arbitrary helper purity assumption is made.
- Unrelated scalar changes and unchanged collection lengths retain existing dependency guards. No general field subscription graph is introduced.

The discovery pass is skipped whenever a conservative full refresh is already required. During discovery, at least 32 dirty rows covering one eighth of the full list trigger a broad refresh; discard the position list and stop discovery. This conservative heuristic bounds dense-list overhead without assuming a particular update stride. It can also choose a broad refresh for a moderately changed subset; that affects performance, not publication semantics. Dirty positions refer only to the current committed order and are cleared before the next flush; they do not survive a reorder or slot reuse.

## Ownership, rejection and cost

Three owned buffers and their isolated draft copies are unchanged. Validation scratch remains separate from the committed key index. Rejected drafts neither rotate the accepted buffer nor publish dirty metadata. Discovery happens only after the accepted final buffer becomes committed. Row keys, generations and stale event checks remain governed by the existing plan.

The fast path still pays O(n) for draft initialization, key extraction/validation and discovery. Discovery additionally reads live text when lengths match. For k dirty rows it then pays approximately O(k × bindings) retained refresh and k snapshot copies, instead of visiting/copying every row. Dense updates retain some comparison/list overhead; the paired diagnostics below quantify the tradeoff. The dirty list retains its allocation high-water mark and can contain up to the existing 20,000-row admission bound.

Semantic string equality deliberately ignores unused text-buffer bytes. Direct rendering observes the live text. Expressions that call opaque helpers, which could inspect storage, remain on the conservative path. This is not a new equality rule for ordinary Goose records.

## Evidence and resume point

`src/runtime/collections/DirtyChecks.gsx` and `dirty-data.goose` are an independent four-field schema. Test-only instrumentation in `scripts/build-collection-checks.py --dirty` counts actual retained refresh visits; it is absent from production builds. Chromium/Firefox checks cover unsorted/repeated subsets, whole-record replacement, nested row helpers, twelve changing subsets checked against an independent JS model, net-zero edits, rejected second drafts, combined selection/data changes, reorder plus edits, rebuilding the same keys, text-only/boolean-only changes, dense edits and the last byte of a 256-byte string. Existing collection regressions remain required.

The B076 source baseline is retained in `results/collection-dirty/b076-source`; its passed archived renderer is `20261209T201036Z-7d9dbb24`. The initial development diagnostic copies are retained under `results/collection-bookkeeping/20261209T210301906497Z-dirty-candidate` and `20261209T210352773386Z-dirty-matched-baseline`. They ran **before** Toby asked to pause, use Node with no-op DOM capabilities and do not measure browser rendering or paint. These early diagnostic samples are retained as development history; the final validation below supersedes their implementation status. Do not treat no-op DOM diagnostics as browser speedups.

## Final browser comparison

Candidate smoke [`20261209T214100Z-e8e5f2d2`](../../results/framework-benchmark/runs/20261209T214100Z-e8e5f2d2/manifest.json) passes the upstream keyed gate and all nine workloads. Matched final run [`20261209T214153Z-d5e435a3`](../../results/framework-benchmark/runs/20261209T214153Z-d5e435a3/manifest.json) passes both keyed gates and all six requested results. It measures the final candidate first and B076 second, reversing the first experiment's order. [Exact statistics and version-role mapping](../../results/collection-dirty/adaptive-comparison.json).

| Case | B076 script / total | Final script / total |
| --- | ---: | ---: |
| Update 10th × 16 | 3.3 / 23.2 ms | 2.1 / 23.2 ms |
| Select row | 0.8 / 5.4 ms | 0.6 / 5.5 ms |
| Swap rows | 1.6 / 26.6 ms | 1.7 / 25.9 ms |

Update script time decreases about **36%**, but total duration is unchanged. Selection/swap results are mixed; no universal win is claimed. Paint medians are 18.7→20.9 ms for update, 3.6→3.8 for selection and 22.0→22.4 for swap. Medians of separate trace metrics do not add to the median total. There are seven samples per case plus ten extra selection samples. The machine was user-confirmed quiet; CPU/power/display remain uncontrolled, the run is headless and upstream role ordering is not randomized.

The initial candidate smoke `20261209T213601Z-d523e882` and first matched run `20261209T213634Z-b7d1986f` are retained. That earlier implementation measured update script 3.3→2.4 ms, total 23.4→23.2 ms; selection 5.3→5.5 and swap 24.8→25.0 ms total. [Initial comparison](../../results/collection-dirty/comparison.json). It supports the direction of the update CPU improvement; do not merge samples or attribute its numbers to the final binary.

## Sparse, dense and net-zero diagnostics

`scripts/profile-collection-dirty.py` builds isolated copies of the B076 and current generated clients with identical Goose mutation probes. `profile-collection-dirty.mjs` alternates version order for each of 100 paired samples, resets deterministic identical row data, runs 16 event/flush operations, and checks matching logical state checksums and host-write counts. Actual mutation remains Goose. These diagnostics exclude browser decoding, DOM operations and paint; they are not upstream scores.

The [final profile](../../results/collection-dirty/diagnostic-20261209T214440761959Z/profile.json) retains every sample; [build/source hashes](../../results/collection-dirty/diagnostic-20261209T214440761959Z/build.json) identify both copies.

| Shape | Rows | B076 | Final | Change |
| --- | ---: | ---: | ---: | ---: |
| Sparse, unsorted/repeated indices | 1,000 | 2.201 ms | 0.430 ms | 80% less |
| Changing subset | 1,000 | 2.194 ms | 0.547 ms | 75% less |
| Every row | 1,000 | 1.379 ms | 1.447 ms | 5% more |
| Net-zero edits | 1,000 | 2.199 ms | 0.424 ms | 81% less |
| Sparse, unsorted/repeated indices | 10,000 | 24.459 ms | 7.139 ms | 71% less |
| Changing subset | 10,000 | 24.492 ms | 7.144 ms | 71% less |
| Every row | 10,000 | 15.528 ms | 16.105 ms | 4% more |
| Net-zero edits | 10,000 | 24.176 ms | 7.189 ms | 70% less |

Single-row and same-length-text probes also pass; their timings are in the raw profile. The [pre-density profile](../../results/collection-dirty/diagnostic-20261209T213903224607Z/profile.json) showed dense penalties around 9–10%, motivating the conservative fallback. Distinct sessions are not a controlled causal estimate of the fallback alone, but both retain their paired baseline. Adopted for targeted sparse/no-op CPU savings with the measured dense cost explicit. No prediction of complete application or end-to-end speedup is made.

This profile still lacks general stores, per-field dynamic subscriptions, nested lists, row-local state, async draft recovery and runtime-sized collection SSR/resumption. See [refresh foundations](collection-refresh.md), [bookkeeping evidence](collection-bookkeeping.md) and [client profile](client-collections.md).

Current verification: **74 collection browser checks**, **38 site checks**, **11 compiler CLI checks** and **15 publication checks** pass. Nine shared runtime/text conformance cases also pass native ASan/UBSan and Wasm, including ignored string slack and a changed final live byte (LSAN remains disabled). Final Wasm is **116,278 bytes raw / 32,663 gzip**, versus B076's 114,484 / 32,150: +1,794 raw / +513 gzip bytes, with the bridge unchanged. The earlier development snapshot and source/asset hashes are in [the initial candidate manifest](../../results/collection-dirty/candidate-20261209T211114Z/manifest.json); [pending.json](../../results/collection-dirty/pending.json) records completed validation and the final artifact IDs. This snapshot is not a passed upstream timing run.
