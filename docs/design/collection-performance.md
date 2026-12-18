# Collection performance investigation

December 8, 2026; B067. The goal is to improve runtime performance while preserving a simple source language and fast builds. This first change targets the general experimental client collection compiler/runtime. It does not change GSX authoring, the default resumable backend, or the standard benchmark workload.

## Finding

Baseline upstream run: [`20261209T034829Z-a11ae3be`](../../results/framework-benchmark/runs/20261209T034829Z-a11ae3be/manifest.json). Creating 10,000 rows took a median **1,628.2 ms total**, including **1,177.9 ms script**. Solid and Svelte took about 475–478 ms total, with 51–62 ms script. Paint medians were much closer (roughly 400–440 ms across implementations). The main gap was script execution, especially insertion, rather than evidence that Goose's computation or memory model is inherently too slow.

The original bridge parsed a fresh HTML fragment, indexed bindings and inserted into the live DOM separately for every row. A diagnostic event/commit profile attributed approximately 98% of the 10,000-row action to `host_collection_place`, with 10,000 calls. That includes host-side decoding, parsing, binding registration and insertion; it is not a measurement of Wasm/JS crossing overhead alone.

## Implemented change

The [Goose compiler](../../packages/compiler/collections.goose) now gathers adjacent fresh rows into groups of at most **128**. It serializes each group in document order and sends it to the [generic host insertion capability](../../packages/browser/collection-bridge.js). The host validates the new slot identities, parses one fragment, indexes the generated bindings and inserts that fragment once.

Goose still owns collection data, identities, generations, matching, LIS moves, output order, content and event actions. Retained rows stop a fresh run; retained DOM and uncontrolled input state survive. Per-row text/attribute updates remain selective. This adds no language syntax and no benchmark-specific application logic to JavaScript. The bounded fragment size is a limit on row count, not a fixed byte limit independent of the compiled row template.

## Diagnostic evidence

| Action | Before median event/commit | After median event/commit |
| --- | ---: | ---: |
| Create 1,000 rows | 32.8 ms | 12.3 ms |
| Create 10,000 rows | 1,304.2 ms | 132.6 ms |

Insertion calls fell from 1,000 to 8 for the smaller case, and from 10,000 to 79 for the larger one. These are three-sample **instrumented, unthrottled diagnostics**, not replacements for upstream scores. They omit paint timing. CPU samples include reset/setup work; the per-action event/host durations isolate the named operation.

- [Baseline profile](../../results/collection-profiles/20261209T051301302Z-baseline/profile.json), using the stored baseline entry.
- [Batched profile](../../results/collection-profiles/20261209T051503476Z-batched/profile.json).
- [Profiler](../../scripts/profile-collections.mjs); `.cpuprofile` files can be loaded into Chrome DevTools. Start the pinned server on reserved port 5591 first, then run `node scripts/profile-collections.mjs --label NAME [--entry PATH]`. Profile labels do not change the application.

## Upstream confirmation

Run [`20261209T051631Z-0703dd76`](../../results/framework-benchmark/runs/20261209T051631Z-0703dd76/manifest.json) passed all six upstream keyed checks and all **54 CPU case/build measurements**. Both runs use the same browser binary, upstream revision, reference builds and three-sample settings (plus ten extra selection samples). The source GSX and data helpers are unchanged. Raw before/after values are stored in [collection-optimization.json](../../results/collection-optimization.json).

| Case | Before total median | After total median | Change |
| --- | ---: | ---: | ---: |
| Create 1k | 85.9 ms | 50.5 ms | 41.2% lower |
| Replace 1k | 87.7 ms | 59.2 ms | 32.5% lower |
| Update 10th | 27.3 ms | 25.3 ms | 7.3% lower |
| Select row | 7.3 ms | 6.7 ms | 8.2% lower |
| Swap rows | 26.0 ms | 26.2 ms | 0.8% higher |
| Remove row | 18.8 ms | 20.0 ms | 6.4% higher |
| Create 10k | 1628.2 ms | 570.4 ms | 65.0% lower |
| Append 1k | 96.1 ms | 54.6 ms | 43.2% lower |
| Clear 1k | 47.1 ms | 36.6 ms | 22.3% lower |

The main result is the creation/append improvement. For 10,000 rows, script median fell from **1,177.9 to 151.0 ms**, while paint stayed similar (**419.9 to 414.6 ms**). This supports the host-insertion diagnosis. Swap/removal were slightly slower in this small sample; those retained-row paths need repetition before concluding whether there is a regression. Do not interpret every difference as an effect of batching or claim framework superiority from three shared-machine samples.

Within the new run, create-10k totals are Gandr **570.4 ms**, Solid **428.8 ms**, Svelte **435.3 ms** and Vue **493.2 ms**. Gandr remains about 33%, 31% and 16% slower respectively on this case. That is much closer than the original gap, but the performance goal is not achieved. Reference results also changed between runs, so use the same-run table when comparing frameworks.

The `/performance` page publishes the new complete six-build run. Earlier artifacts and raw downloads remain immutable and hash-validated. The publisher also retains summary download URLs when a newer run with the same comparison group becomes current. Twelve publication gates and 35 website checks pass.

## Simplicity, builds and correctness

The benchmark GSX and ordinary Goose data helpers are unchanged. [Five warm build samples](../../results/collection-build-times.json) have medians of approximately **10.1 ms GSX** and **8.5 ms Wasm**; the compiler executable was already built. This is a small-component measurement on a warm development machine, not a cold full-stack build or Rust comparison. Rebuilding the changed native compiler itself took roughly 1.15 seconds in the first build, including GSX generation. Wasm grew from 102,810 to **103,324 bytes** (+514 bytes, about 0.5%).

[Twenty collection checks](../../results/collections-checks.json) pass in Chrome and Firefox. They cover the standard 10,000-row workload, selective updates, staged publication, stale generations, keyed moves, invalid-draft behavior and a different record/markup schema. The new mixed-insertion check crosses batch boundaries before, between and after retained rows, preserving exact order, escaped Unicode content and uncontrolled input identity. The upstream keyed gates also passed for all six builds before timing.

## Leptos implementation review and revised priorities

Reviewed after Toby asked whether the priority list incorporated Leptos optimizations. The first batching pass was driven by our profiles; there had not been a systematic Leptos optimization audit. This review inspected the exact pinned **Leptos 0.8.23**, **Tachys 0.2.19** and **reactive_graph 0.2.16** sources used by our reference build, rather than relying on the historical architecture document alone.

The [local benchmark adapter](../../results/framework-benchmark/runs/20261209T090313Z-4d338aa2/references/leptos-latest/src/lib.rs) already uses `template!` for every row, `ArcRwSignal<String>` per label, `Selector` for selection, and `For` for keyed identity. Its production build enables event delegation, wasm-bindgen string interning, LTO and wasm-opt O4. Those settings optimize the **Leptos reference**; they do not mean Goose has adopted the same machinery. Rust/Binaryen flags are not interchangeable with goosew's direct Wasm optimization levels.

| Technique observed in Leptos | Gandr status / implication |
| --- | --- |
| Cached static DOM template, cloned for each instance | Missing. Our bounded HTML fragments still regenerate, transfer and parse complete row markup. Move template cloning up the list. |
| Structural DOM traversal and retained render-state references | Our bridge instead queries binding markers and indexes every element in a string-keyed map. Explore compiler-generated binding locations together with cloning, retaining only necessary targets. |
| Per-row reactive label handles | We publish only changed DOM values, but still copy/compare records and scan the list. Investigate row-specific invalidation without changing the agreed ownership/draft semantics. |
| Selection-specific subscriber notification | Our collection profile scans all rows. The pinned `Selector` implementation only notifies matching old/new subscribers, but itself loops over registered keys; do not describe it as an unconditional O(1) implementation. |
| Delegated events and retained keyed identity | Already implemented independently in our generic bridge/runtime, including generation checks and LIS-based moves. No reason to add these again. |
| Interned stable strings | A later bridge optimization: cache static template/attribute metadata rather than repeatedly encoding/decoding it. Preserve dynamic UTF-8 content. |
| Explicit empty-list diff branch | Present in Tachys, but its keyed clear application still unmounts children individually. Bulk clear is our profile-driven candidate, not a confirmed Leptos bulk-removal optimization. Preserve disposal and static siblings. |

Source evidence: [ViewTemplate documentation](https://docs.rs/leptos/latest/leptos/prelude/struct.ViewTemplate.html), [reactive graph overview](https://book.leptos.dev/appendix_reactive_graph.html), and the installed pinned files `tachys-0.2.19/src/view/template.rs` (`build`), `renderer/dom.rs` (`get_template`, `clone_template`, `intern`), `html/element/mod.rs` (`hydrate`), `view/keyed.rs` (`diff`, clear application) and `reactive_graph-0.2.16/src/computed/selector.rs` (`new_with_fn`). These are under `.tools/benchmark-cargo/registry/src/index.crates.io-1949cf8c6b5b557f/`.

### Recommended next investigations; not implemented or approved for pickup

The earlier ordering put clear first and template cloning third. The source review strengthens the case for moving cloning and binding locations first. These remain experiments to compare against our current batched path, not assumed wins.

1. **Cached DOM templates plus compiler-generated binding locations — completed as B068.** Clone static structure and send only dynamic values. Remove unnecessary binding markers/map entries as part of this path. Preserve bounded batching: replacing 79 grouped calls with thousands of per-field Wasm/JS calls could lose the gain. No new authoring syntax is needed.
2. **Cheaper removal/clear.** Batch DOM removal and clean up bindings through direct ownership instead of descendant queries, preserving scopes, generations, retained rows and surrounding static DOM.
3. **Selective row invalidation.** Use compiler/runtime dependency information so unchanged rows do not rerun comparisons, and selection changes reach the relevant rows. Leptos supplies implementation guidance; the public design remains Solid 2.0-inspired. Do not expose the removed Solid 1.x `createSelector` API. Solid 2 uses general projection/store mechanisms instead ([official migration guide](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/MIGRATION.md), [store guidance](https://github.com/solidjs/solid/blob/main/documentation/solid-2.0/04-stores.md)).
4. **Cache static bridge metadata.** Reuse attribute names/template identifiers and avoid unnecessary string transfers. Measure this after the template path changes the traffic profile; this does not eliminate conversion of dynamic UTF-8 text.
5. **Fewer value copies.** Profile draft, staging, committed and slot storage after host costs fall. Leptos' per-row handles avoid copying every label buffer when its list is cloned, but its mutation/ownership model cannot replace our staged drafts without a semantic design review.

Static-string SSR generation is another Leptos technique relevant to the eventual native renderer, but it will not improve these client-only table scores. Keep it with B020/SSR work rather than inflating this benchmark pass. Each proposed optimization must retain simple Goose authoring, build-speed measurements and existing correctness gates.

The existing 20,000-row/256-byte-string limits, missing collection SSR/resumption and lack of general async lowering remain unchanged. Memory/startup, isolated headful runs, native server performance and real LLM authoring evaluations remain separate work under B063 and the language backlog.

## Selected follow-up: B068

Toby selected cached DOM templates and compiler-generated binding locations. The [implementation and evidence](collection-templates.md) record the completed validation and adoption of the cached-template backend; other recommendations remain queued.

## Remaining sequence selected December 9

Toby authorized selective row invalidation, retained-update static metadata caching and copy reduction as B072–B074, plus descriptions on the performance page (B071). See [collection-refresh.md](collection-refresh.md) for the current contract, validation and measurements. B070 completed the separate bulk-removal proposal. Historical tables above retain their original builds and shared-machine limitations.
