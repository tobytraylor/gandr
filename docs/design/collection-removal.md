# Bulk collection clear and removal

December 9, 2026; B070. This is the next experiment after [cached DOM templates](collection-templates.md). The source language and benchmark application are unchanged. Implementation and correctness validation are complete. After Toby reported other workloads during the initial measurements, a matched quiet before/after run confirmed a targeted clear improvement. Other differences remain small and mixed; this is not a general performance win.

## Removal paths

The Goose reconciliation plan still validates keys and determines retained/removed identities before touching DOM. Single-row removal keeps its direct slot/generation call. Multiple partial removals use one bounded identity packet, ordered according to the old list. The host validates every slot/generation and rejects duplicates before changing DOM or binding ownership. Adjacent removed nodes are deleted as ranges; retained nodes stop each range.

Complete replacement/clear uses a scope generation/count guard. `Plan.generation` is a monotonically increasing creation counter; the host retains the maximum generation it has instantiated. Neither side decrements it when a row is removed. A complete clear must match this generation and the live row count.

The guard protects the owned identity set: at the same creation generation, membership can only shrink, reorder or have values updated. If the live count is unchanged too, the identity set is unchanged. Adding or reusing an instance increments its generation. This is an identity-set guard, not a data revision, async-operation version or substitute for cancellation. Separate runtime instances have separate host closures and counters.

For a parent that contained only the list boundary at mount, the host can clear its children in one operation, retaining the original boundary. Where static siblings exist, it verifies the contiguous owned run and deletes only that range. A complete clear releases row-owned binding maps while preserving root bindings. Partial removal preserves all retained references. The compiler/runtime controls this region; arbitrary third-party edits to its owned DOM are not a supported mutation mechanism.

Goose still visits the slots and invalidates/recycles removed identities; bulk DOM removal does not bypass that work. This client profile has no row-local async tasks/effects or nested list owners, so it does not implement their future cleanup semantics. New ownership hooks must be reviewed before extending this optimization to those cases.

## Wire and bounds

The experimental manifest is format **3**, `domProtocol: "cached-template-v2"`; bridge and Wasm must match. The insertion packet remains B068's 128-row cached-template format. A partial removal packet is a little-endian u32 count followed by u32 slot / signed i64 generation pairs. Count is bounded by 20,000, for a maximum packet size of **240,004 bytes**. The common full-clear path sends only a generation and count. Borrowed packet memory never outlives the synchronous import.

## Correctness evidence

[Thirty-six Chrome/Firefox collection checks](../../results/collections-checks.json) pass. New coverage includes contiguous removal runs around retained rows, uncontrolled input state, single-row removal, static controls before/after a list, focus, root binding updates, repeated empty clears, slot reuse and stale callbacks. Malformed/truncated, duplicate and stale partial/full identity packets leave DOM and binding maps unchanged. Scope checks reject an old same-sized list and a wrong count; valid clear also works after the most recently created row was removed.

Fixtures: [RemovalChecks.gsx](../../packages/runtime/collections/RemovalChecks.gsx) and [ordinary Goose helpers](../../packages/runtime/collections/removal-data.goose), in addition to the benchmark and earlier independent schema.

## Measurement process

Initial instrumented diagnostics were noisy and did not establish a reliable speedup. All attempts remain under [collection-profiles](../../results/collection-profiles): the first packet-all prototype, simplified complete validation and final scope guard. The 15-sample clear diagnostics include two timing clusters; their medians varied between sessions. We did not use those medians as published benchmark gains. The profiler now supports `--cases clear1k --count 15` for focused diagnostics.

The seven-sample focused upstream attempt `20261209T070012Z-fccb903b` was interrupted with exit 143 after 10 of 12 case/build files. It is retained as **failed**, not published as a complete comparison. Because the old runner had no checkpoint, unavailable environment/build timing metadata is labeled unavailable rather than reconstructed. Its completed Goose clear sample is provisional, not the adoption evidence.

The runner now atomically checkpoints metadata before launching measurements and handles SIGTERM through failed-run finalization and owned-server cleanup. [The intentional interruption check](../../results/benchmark-interruption-check.json) verified this behavior using run `20261209T071449Z-9d24d5b3`. That smoke attempt is intentionally retained as failed. Checkpoints do not replace final result validation; abrupt SIGKILL cannot be guaranteed to run cleanup.

The focused retry `20261209T071503Z-ddc8c59a` passed all 12 case/build results at seven repetitions. Gandr clear-1k median was **15.5 ms** (12.3 ms script), versus B068's three-sample **21.5 ms**. Replace-1k median was **50.4 ms**, versus 47.5 ms, with lower script and higher paint; counts and shared-machine variation limit that cross-run inference. The complete nine-case run [`20261209T072023Z-7480794f`](../../results/framework-benchmark/runs/20261209T072023Z-7480794f/manifest.json) passed all six keyed gates and all **54 CPU case/build measurements**. The browser, reference builds, upstream revision, case set, repetition settings and application source match the B068 baseline. [Machine-readable comparison](../../results/collection-removal-optimization.json).

| Case | B068 median | Bulk removal median | Change |
| --- | ---: | ---: | ---: |
| Create 1k | 42.7 ms | 42.7 ms | 0.0% lower |
| Replace 1k | 47.5 ms | 50.0 ms | 5.3% higher |
| Update 10th | 26.0 ms | 26.0 ms | 0.0% lower |
| Select row | 6.1 ms | 6.1 ms | 0.0% lower |
| Swap rows | 28.4 ms | 27.1 ms | 4.6% lower |
| Remove row | 20.1 ms | 25.6 ms | 27.4% higher |
| Create 10k | 522.2 ms | 539.4 ms | 3.3% higher |
| Append 1k | 51.2 ms | 53.0 ms | 3.5% higher |
| Clear 1k | 21.5 ms | 17.9 ms | 16.7% lower |

Clear improved **21.5→17.9 ms** total and **18.4→14.8 ms** script. Several other totals increased, including replace and single-row removal; do not describe the pass as faster across the suite. The higher single-row removal total prompted the seven-sample follow-up [`20261209T073321Z-047ffba9`](../../results/framework-benchmark/runs/20261209T073321Z-047ffba9/manifest.json). It passed all six selected case/build results; Gandr measured **20.7 ms** total, **1.4 ms** script and **18.2 ms** paint, versus the full run's 25.6 / 1.3 / 23.1 ms. The larger total increase did not reproduce in that sample. This supports a paint/measurement-variation explanation but does not prove absence of regression; longer alternating/isolated runs remain queued.

That complete nine-case run was initially published; the quiet six-framework refresh below now supplies the performance matrix. Focused measurements stay separately labeled in history; no cell is replaced with a faster value from another run. Prior artifacts/downloads remain preserved.

## Build and delivery cost

[Five warm component builds](../../results/collection-removal-build-times.json) have median stages of **8.9 ms GSX** and **8.4 ms Wasm** (approximately 17 ms combined), with the compiler executable already built. This is not a cold whole-stack build or Rust comparison.

| Changed asset | B068 raw / gzip | Bulk removal raw / gzip |
| --- | ---: | ---: |
| Wasm | 115,319 / 32,853 bytes | 116,308 / 32,981 bytes |
| Generic collection bridge | 8,288 / 2,791 bytes | 12,155 / 3,625 bytes |

The combined changed-asset gzip cost is **962 bytes**. Unchanged vendor/runtime assets remain part of total delivery. The public language and benchmark helpers are unchanged. Fourteen publication checks and 35 website checks validate raw statistics, hashes, retained downloads and the selected-case/full-matrix boundary.

## Remaining scope

This pass does not add selective row invalidation, projection APIs, static metadata caching for retained updates, fewer record/string copies, SSR/resumption or async lowering. Those remain separate queued items. Evaluate each remaining experiment against delivery size, build latency and ownership-guard complexity as well as its targeted timings.

## Quiet-machine verification

Toby confirmed the machine was quiet before these measurements. Earlier busy-machine runs remain unchanged and separately labeled; their small timing differences should not be attributed confidently to code changes.

Run [`20261209T074649Z-f303aa79`](../../results/framework-benchmark/runs/20261209T074649Z-f303aa79/manifest.json) measured the exact archived B068 and B070 renderers in the same upstream invocation, with seven samples per case plus ten extra selection samples. Both passed keyed checks and all **18 case/build results**. Renderer hashes were verified before and after; only package discovery labels changed. The original manifests/source archives are stored per role. [Matched comparison data](../../results/collection-removal-quiet-comparison.json).

| Case | Quiet baseline | Quiet bulk removal | Change |
| --- | ---: | ---: | ---: |
| Create 1k | 42.5 ms | 41.8 ms | 1.6% lower |
| Replace 1k | 46.8 ms | 45.4 ms | 3.0% lower |
| Update 10th | 24.1 ms | 23.5 ms | 2.5% lower |
| Select row | 6.0 ms | 5.5 ms | 8.3% lower |
| Swap rows | 25.7 ms | 25.4 ms | 1.2% lower |
| Remove row | 18.0 ms | 18.9 ms | 5.0% higher |
| Create 10k | 470.6 ms | 468.3 ms | 0.5% lower |
| Append 1k | 54.1 ms | 56.4 ms | 4.3% higher |
| Clear 1k | 21.6 ms | 16.3 ms | 24.5% lower |

The matched quiet run supports retaining the targeted clear optimization: **21.6→16.3 ms**, approximately **25% less time**. The other differences are much smaller and mixed. CPU/power/display were not isolated, trials used the upstream ordering rather than randomized interleaving, and seven samples do not establish a universal framework speedup.

The separate quiet six-framework refresh [`20261209T075314Z-b11e563d`](../../results/framework-benchmark/runs/20261209T075314Z-b11e563d/manifest.json) passed all **54 case/build measurements** at the normal three-sample setting. It is the primary website matrix; the seven-sample matched experiment is archived separately. No table cells are merged between the two runs. Workload context is recorded as user-confirmed quiet, not a claim of CPU isolation. Fourteen publication/integrity checks also cover archived comparison byte preservation and rejection of changed artifacts or different application sources.
