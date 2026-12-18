# Cached collection DOM templates

December 8, 2026; B068, the first selected follow-up to the [Leptos optimization review](collection-performance.md#leptos-implementation-review-and-revised-priorities).

## Change

The [Goose collection compiler](../../packages/compiler/collections.goose) now emits one static row template, binding descriptors and a `row_values` function. Descriptors identify targets by element-child paths and expected tags; static text does not shift those paths. The [generic browser host](../../packages/browser/collection-bridge.js) parses the template once, clones the static DOM and retains direct references to the binding targets. Dynamic values use text/attribute APIs rather than HTML insertion. New rows contain no `data-gx-node` indexing markers.

Goose remains responsible for application records, values, identity, generations, keyed matching, LIS moves and output order. Fresh runs still stop at retained rows and contain at most 128 items. Each packet sends only slot/generation and dynamic UTF-8 values, not complete HTML. The host validates the full packet before updating DOM or ownership maps. Each row owns its binding map, so removal no longer queries descendants to find bindings. DOM removal itself is still per row; this does not implement the separate bulk-clear proposal.

There is no new authoring syntax and no handwritten JavaScript benchmark behavior. The benchmark GSX and its Goose data helpers are unchanged. No field tracking, projection API, collection SSR, resumption or async lowering is introduced. See [the versioned wire contract](client-collections.md#cached-row-dom-protocol-b068) for format 2 / `cached-template-v1`; bridge and Wasm must be rebuilt together.

## Diagnostic evidence

The diagnostic profiler was run against both builds in this session, with three samples per case. These are **instrumented, unthrottled event/commit timings**, not benchmark scores or paint times. CPU profiles also include setup/reset work; the action durations below exclude it.

| Action | Archived B067 batched HTML | Cached template |
| --- | ---: | ---: |
| Create 1,000 rows | 12.9 ms | 6.4 ms |
| Create 10,000 rows | 151.4 ms | 79.9 ms |
| Clear 1,000 rows | 8.1 ms | 1.5 ms |

Source profiles: [batched HTML recheck](../../results/collection-profiles/20261209T060630743Z-batched-html-recheck/profile.json), [cached templates](../../results/collection-profiles/20261209T060540016Z-cached-templates/profile.json). The archived B067 entry carries its original bridge and Wasm.

All **26 collection browser checks** pass in Chrome and Firefox. The new checks verify one template parse across 10,000 rows, no row binding markers, paths through static text and nested components, initial/later boolean attributes, and rejection of truncated, oversized and colliding packets without partial DOM publication. Existing checks preserve staged writes, selective updates, keyed identity/minimal moves, stale-generation rejection, invalid-draft handling, escaped Unicode, uncontrolled input state and mixed insertion boundaries.

## Upstream run

Run [`20261209T060710Z-ff21dc70`](../../results/framework-benchmark/runs/20261209T060710Z-ff21dc70/manifest.json) passed all six keyed gates and **54 CPU case/build measurements**. Compared with B067, the browser, reference builds, upstream revision, cases, repetition settings and source application are unchanged. Original artifacts are retained. [Machine-readable comparison](../../results/collection-template-optimization.json).

| Case | B067 total median | Cached template total median | Change |
| --- | ---: | ---: | ---: |
| Create 1k | 50.5 ms | 42.7 ms | 15.4% lower |
| Replace 1k | 59.2 ms | 47.5 ms | 19.8% lower |
| Update 10th | 25.3 ms | 26.0 ms | 2.8% higher |
| Select row | 6.7 ms | 6.1 ms | 9.0% lower |
| Swap rows | 26.2 ms | 28.4 ms | 8.4% higher |
| Remove row | 20.0 ms | 20.1 ms | 0.5% higher |
| Create 10k | 570.4 ms | 522.2 ms | 8.5% lower |
| Append 1k | 54.6 ms | 51.2 ms | 6.2% lower |
| Clear 1k | 36.6 ms | 21.5 ms | 41.3% lower |

The creation/replacement, append and clear improvements support adopting this path as the collection backend. Create-10k script median fell **151.0→90.1 ms**; paint was **414.6→423.1 ms**, so total gains are smaller than event-only diagnostic gains. Current same-run create-10k totals are Gandr **522.2 ms**, Solid **468.1 ms**, Svelte **496.3 ms**, Vue **534.5 ms**, Leptos **584.9 ms** and React **608.9 ms**. Gandr remains about **12% behind Solid** and **5% behind Svelte** on this case; close margins against other frameworks are exploratory, not a general superiority claim.

Update and swap total medians increased slightly. Their script medians decreased (**3.8→3.2 ms** update, **2.9→2.3 ms** swap), while paint increased; total sample ranges overlap. This is not evidence to promise a universal speedup or a proven absence of regression. Longer alternating/isolated measurements remain B063 follow-up; the small headless shared-machine sample limits inference.

The page now publishes the complete cached-template run and preserves earlier run downloads. Twelve publication gates and 35 website checks validate the selected matrix separately from benchmark correctness.

## Build and delivery cost

[Five warm component builds](../../results/collection-template-build-times.json) have median stages of **9.5 ms GSX** and **8.4 ms Wasm**, with the native compiler executable already built. This is not a cold full-project build or a Rust comparison.

| Changed asset | B067 raw / gzip | Cached template raw / gzip |
| --- | ---: | ---: |
| Wasm | 103,324 / 30,897 bytes | 115,319 / 32,853 bytes |
| Generic collection bridge | 6,134 / 2,001 bytes | 8,288 / 2,791 bytes |

The combined changed-asset gzip cost is **2,746 bytes**. Common vendor/runtime assets are excluded from this delta and remain part of complete delivery. This first wire encoding favors a simple explicit contract, not minimum binary size.

## Remaining work

The other priority-list items remain queued under B063. This pass implements cached templates/compiled binding locations and the associated direct binding ownership cleanup. Further bulk DOM clear/removal, selective row invalidation, retained-update static metadata caching and record/string-copy reductions are separate experiments. Keep staged state and scope safety intact; evaluate performance, delivery size and build time together.
