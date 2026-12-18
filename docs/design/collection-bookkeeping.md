# Collection bookkeeping profile and refinement

December 9, 2026; B076. Toby selected profiling and reducing bookkeeping in update/swap paths. This pass preserves authoring syntax, the benchmark application/helpers, DOM operations, staged reads, draft rejection, keyed identities and generation checks. Broader dirty-row tracking and string representation changes remain queued.

## What the measurements found

[Phase data and exact instrumented sources](../../results/collection-bookkeeping/phase-comparison.json) separate draft copies, helpers, validation, key extraction, unchanged-key checks, reconciliation and flush work. The diagnostic compiles a separate generated Goose copy, runs it in Node with no-op DOM imports, and uses a high-resolution host clock. It measures model work, not DOM decoding, layout or paint. Phases are inclusive and overlap; they cannot simply be summed. The production Wasm contains no profiling imports.

Each diagnostic has 100 samples per case after warmup, with untimed fresh setup. Sample data is cloned before the next setup and checked for the expected flush and host-call counts. The initial `*-baseline` attempt exposed a mutable-sample bug and is retained with `invalid.json`; it is not used. Valid baseline attribution is `*-baseline-frozen`. A ten-sample archived-source reproduction also checks that the baseline can be reconstructed independently of the current compiler output.

For 16 updates of 1,000 rows, draft copying was only about 0.12 ms of the 5.22 ms no-DOM action. Validation took about 0.70 ms, and flush about 4.32 ms. The existing whole-record comparison before slot snapshot copying was a costly part of flush: replacing only that guard in a diagnostic copy lowered the action median to about 3.40 ms. This was the basis for a simpler production copy path, rather than a new dirty-row API.

| Diagnostic, no DOM/paint | Before | Final bookkeeping | Less time |
| --- | ---: | ---: | ---: |
| 1k rows, 16 updates | 5.224 ms | 2.561 ms | 51.0% |
| 1k rows, swap | 0.474 ms | 0.208 ms | 56.1% |
| 10k rows, 16 updates | 50.444 ms | 31.527 ms | 37.5% |
| 10k rows, swap | 3.833 ms | 2.318 ms | 39.5% |

These instrumented results explain costs; they are not upstream benchmark scores. The independent browser timing results below are the adoption evidence.

## Changes

1. **Cheaper snapshot maintenance.** When collection data commits, copy retained fixed records into slot snapshots without a second whole-record equality walk. Bulk copying proved cheaper here, despite writing unchanged snapshots. Scalar-only refreshes still avoid these copies, and rendered text/attributes still update only when values change. The earlier B074 copy guard is superseded for this profile.
2. **Smaller validation work.** Validation uses a power-of-two prefix sized for at most 50% occupancy, clearing only that prefix. A 1,000-key validation clears 2,048 entries. Expanding or shrinking the next window clears its entire active prefix, so stale input indices cannot be read. The 20,000-key admission limit remains unchanged.
3. **Narrower index storage and reuse.** Input/slot indices plus one fit in i32; both 65,536-entry tables now use i32, saving 512 KiB of table storage. This is a storage calculation, not a claim about total committed Wasm memory. Reconciliation uses the current committed key index instead of clearing/rebuilding it at entry. All matches are resolved before slot mutation. Membership changes rebuild it afterward; reorders retain the mapping. Validation scratch remains separate.

No validation step is removed, no unchecked public bypass is introduced, and no DOM protocol change is needed. General record scans, duplicate checks and LIS move planning remain. This does not implement field tracking, arbitrary helper-write instrumentation, collection SSR or resumption.

## Correctness and upstream measurements

All **54 Chrome/Firefox collection checks** and **11 compiler CLI checks** pass. [Eight additional model checks](../../results/collection-bookkeeping-checks.json) run the same ordinary Goose source under native ASan/UBSan and Wasm. They cover zero/negative keys, forced collision/wraparound chains, validation window growth/shrinkage, maximum capacity, rejected duplicates preserving the committed index, retained reorder identities, slot reuse and monotonic generations. DOM imports are no-ops in these model checks; browser checks supply the DOM evidence. LeakSanitizer is disabled under the existing environment, not a leak-free claim.

An initial broader smoke attempt `20261209T200840Z-b7200573` was stopped when Toby clarified the scope; it remains failed. Subsequent runs use only Gandr. Candidate smoke [`20261209T201036Z-7d9dbb24`](../../results/framework-benchmark/runs/20261209T201036Z-7d9dbb24/manifest.json) passed the upstream keyed gate and all nine workloads. Its exact uninstrumented entry was archived for timing.

Toby confirmed the machine was unused. Seven-sample same-invocation comparison [`20261209T201125Z-99e95c04`](../../results/framework-benchmark/runs/20261209T201125Z-99e95c04/manifest.json) measured prior Gandr `20261209T090313Z-4d338aa2` against the candidate. Both keyed gates and all four case/build results passed. [Raw comparison summary](../../results/collection-bookkeeping/comparison.json).

| Upstream case | Prior total / script / paint | New total / script / paint |
| --- | ---: | ---: |
| Update 10th | 28.4 / 3.9 / 21.5 ms | 24.8 / 3.5 / 18.8 ms |
| Swap rows | 28.8 / 3.2 / 22.1 ms | 30.0 / 1.7 / 26.1 ms |

Update scripting fell about **10%**, and total about **13%**. Swap scripting fell about **47%**, but total rose about **4%**, with higher paint. This prompted one stability recheck rather than a claim of a universal speedup.

Fifteen-sample swap-only comparison [`20261209T201430Z-41bd7a66`](../../results/framework-benchmark/runs/20261209T201430Z-41bd7a66/manifest.json) reversed the build order (candidate first). Both keyed gates and both results passed. [Stability summary](../../results/collection-bookkeeping/swap-stability.json).

| Swap recheck | Prior | New |
| --- | ---: | ---: |
| Total median | 31.3 ms | 31.8 ms |
| Script median | 3.2 ms | 1.6 ms |
| Paint median | 25.8 ms | 27.5 ms |

The scripting reduction reproduced at **50%**, while total remained about **2% higher**. Keep the CPU/storage improvement, but do not describe swap latency as improved or dismiss the higher paint time as proven noise. Medians are calculated independently; they do not add. CPU frequency, power and display are uncontrolled; the reversed-order recheck does not establish formal statistical significance.

The Wasm decreases from **115,216 to 114,484 bytes**, or **32,247 to 32,150 bytes gzip**. The generic JavaScript bridge is unchanged. Application/helper source hashes and all measured entry hashes were checked. No other framework timings were rerun after the scope clarification.

## Workflow and related delivery comparison

The runner now defaults to Gandr only and skips reference builds. `--compare-runs` uses archived Gandr renderers; `--all-frameworks` is an explicit opt-in for a later requested refresh. Focused runs cannot replace the six-framework matrix or silently replace its cells. Fifteen publication checks cover this boundary. The existing reference timing table remains unchanged.

B077 adds an artifact-only size table on the performance page: [original B077 inputs and calculated sizes](../../results/collection-dirty/wasm-size-before.json). Leptos uses its saved production artifact; no rebuild or timing rerun was needed. Gzip is calculated at level 9 with mtime=0. This compares this application's Wasm and statically imported JS, excluding HTML, shared CSS/fonts and protocol/cache costs; Gandr has a narrower current framework scope. Compile-time comparison is recorded under B032 for later pickup, not implemented here.

Reproduce diagnostics with `python3 scripts/profile-collection-bookkeeping.py --label NAME --count 100`. Use `--source-dir` pointing to an archived diagnostic directory to reuse its original Goose sources. The snapshot-copy counterfactual is available for an old guarded source with `--snapshot-copy`. Model checks run with `python3 scripts/check-collection-bookkeeping.py`.

## Publication verification

The size section at `/performance#wasm-size` and all five rows were checked against the stored byte counts in native HTTP, Chromium and Firefox, including mobile layouts and build-manifest links. All 35 site checks pass. Live verification also confirms the prior six-framework timing matrix is still `20261209T090313Z-4d338aa2`; no rows/ranks were replaced using the focused timings. The local benchmark listener was stopped after measurements, leaving the site preview on its reserved port.

B078 later adds semantic dirty-row discovery and an adaptive dense-list fallback. Its [contract](collection-dirty.md) records the newer comparison; the current size report and website use that final artifact. The B076/B077 figures above remain historical evidence.
