# js-framework-benchmark integration

## Current publication — December19

The website now selects the single validated ten-entry run
`20261219T210807Z-fa5f207d`: Gandr, Solid, Leptos, React, Vue, Svelte,
Vanilla JS, Vue Vapor, Dioxus and Marko. It contains90 CPU cells and1,450
samples (15 per cell,25 for selection), with all ten keyed gates passed.
Ranks and Gandr-only relative slowdowns are calculated across this same group;
no cells from older runs are merged. Multi-word framework names retain their
own header line, with recorded versions smaller below them.

Vue Vapor3.6.0-rc.5 is a prerelease. Dioxus0.7.2 uses the pinned upstream
committed prebuilt Wasm, not a locally rebuilt artifact. Full source/build
provenance is preserved in the original manifest. Local headless measurements
on a shared development machine are not upstream official scores or a claim
of CPU isolation. The delivery-size section remains explicitly tied to its
older saved artifacts; those sizes are not attributed to this new timing run.

Only the original compact manifest, summary and90 raw result JSON files
(308,753bytes) were appended to Gandr. Tooling, binaries, traces and failed
attempts stay in the independent benchmark fork. Focused publication gates and
the live matrix/raw-download checks in Chromium and Firefox pass. This local
publication does not create a hosted fork or submit an upstream PR.

## Selectable Gandr comparison — December19

The browser matrix replaces the rank/fastest-baseline column with “Gandr compared
with” and a framework selector, initially Solid. Every other displayed framework
is selectable. Each row uses the same run's unrounded median durations and
`(Gandr / reference - 1) * 100`: positive is slower, negative is faster, exact
matches show Same time. Zero-reference cases are explicit. Values and raw data
are not altered, and no benchmark workloads are rerun for selection.

The website generator computes every pairwise label from validated data; the
ordinary GSX controlled-select handler stages the reference and nine label
signals atomically. The normal compiler emits native HTML/state and browser
Wasm; no hand-written JavaScript comparison model is used. This reuses the
existing control/signal APIs after checking Awesome Goose and Goose Index;
no new dependency or community-library migration is needed. Native compilation,
publication arithmetic checks and all nine choices in Chromium/Firefox pass.
The discovered nested conditional memo-mask typing issue is recorded as B345;
it is separate from the supported batched handler used for this UI.

## Current workspace boundary — December17

Execution tooling and reference adapters now live in the independent local fork
`/home/toby/dev/gandr-benchmarks/js-framework-benchmark`, under its `gandr/`
integration. Set `GANDR_ROOT` to select the compiler/runtime checkout; generated
files and new attempts stay in that fork. Setup builds Gandr only by default.
The default runner remains Gandr-only, with explicit all-framework opt-in; timings
require a separately authorized quiet-machine run. The migrated keyed checks and
a single smoke case passed without publishing comparative data.

Gandr keeps `results/`, the website comparison policy, raw-data validation and
GSX presentation. Normal website builds need no upstream checkout or benchmark
dependencies. Core collection tests use a small independent fixture and intercepted
local browser assets rather than starting the upstream server. Validate saved
publication data with `python3 tests/benchmark_publication.py`.

The following sections describe historical integration and measured runs. Old
command paths and source identities document those runs, rather than current
commands in this repository. Use the fork’s `gandr/README.md` for execution.

Current publication refinement: Gandr's checkout keeps original run manifests,
raw result JSON and summaries. The site verifies those bytes/hashes and the
statistics/matrix; complete traces, binaries and execution archives stay in the
benchmark workspace and verified external backup. The export step checks the
complete finalized run before publishing compact data. A site rebuild is not a
new full-archive validation or timing run. See [evidence retention](evidence-retention.md).

## Requested upstream adapter and refreshed publication — December 15

B254 queues preparing the existing Gandr implementation as a reproducible
upstream benchmark entry, checking contribution/correctness requirements,
submitting a PR and collecting a fresh canonical comparison when a quiet machine
is available. Preserve historical artifacts and do not rerun other frameworks
during ordinary optimization passes; the future canonical publication run is a
separately scheduled full comparison. Declare which generated backend and
features the entry actually exercises, including its bounded/experimental scope.
Do not require maintainers to use contributor-local caches or absolute paths.
Track source/build pins, supported commands, actual upstream verification and
PR/merge status. B255 publishes validated numbers and provenance alongside the
separate backend/SSR/streaming comparisons; see
[the full-stack benchmark plan](full-stack-benchmarks.md). This records requested
future work, not an existing submission or new measured result.

Requested December 8, 2026; tracked as B062. Toby authorized the integration and necessary compiler/runtime prerequisites, parking the async/error-recovery requirements discussion. The initial CPU integration is implemented: a real GSX table, pinned upstream runner, stored measured runs and a GSX results route. Focused validation includes 54 collection browser checks, fifteen publication-gate checks and 35 site checks; broader regression evidence is recorded in the individual contracts. The verified local preview publishes the history and raw JSON. These are local research measurements, not official upstream scores or a public internet deployment.

## December19 browser-startup failure and retry policy

The first authorized ten-entry CPU run, `20261219T195840Z-298fe29d`, is retained
as **failed** in the independent benchmark clone. It wrote90 result files, but
Vue Vapor replacement has13 of15 samples after a Puppeteer30s browser/page-target
startup timeout. No workload initialization or timing had begun for that failed
launch. Neither a complete file count nor the otherwise valid cells qualifies
this as a passed publication, and none is imported into Gandr as fresh scores.

The local transport patch now allows one bounded retry of `puppeteer.launch`
only when it raises TimeoutError, before page navigation, warmups or tracing.
Puppeteer's own failure path closes the failed browser. A second timeout or any
other launch error still fails; workload errors never enter this retry block.
The workload, sample counts, trace analysis, statistics and keyed checks are
unchanged. The runner records startup retry counts and captures the reviewed
patch. Four focused retry behavior cases pass. Collect a full new matched run;
do not replace one cell or silently mark the failed attempt successful.

## Primary comparison policy — updated December 9

Optimization iterations now default to Gandr only. Toby explicitly requested preserving the other frameworks’ existing results and deferring one full statistics refresh until later. Use archived Gandr before/after comparisons for targeted improvements; `--all-frameworks` requires an explicit full-refresh request. Focused runs do not replace or merge cells into the stored complete matrix.

Current primary matrix: final collection-refresh run `20261209T090313Z-4d338aa2` (all 54 case/build results). Matched retry `20261209T194241Z-e3c6dd27` measured selection 6.5→5.6 ms, while swap total was slightly higher despite similar script time. The earlier quiet clear experiment remains valid separate evidence. All groups, including the interrupted recheck, stay separate; no scores are merged across runs. [Final refresh contract and evidence](collection-refresh.md).

**Svelte and ranking request:** Toby requested Svelte in the comparison and Gandr ranks beside each median. Svelte 5.60.2 uses the upstream keyed runes workload and production Rollup/Terser build. Run `20261209T034829Z-a11ae3be` passed all six upstream keyed checks and all 54 CPU case/build measurements. The `/performance` matrix uses this single run; the prior five-build run remains in history. Gandr ranks use median total duration against all builds in the same table (1 fastest); ties on unrounded medians share rank, with gaps in subsequent ranks. Existing results remain immutable.

**Previous expansion (historical five-build run):** Toby added React and Vue and requested a dedicated performance page. That group was Gandr, Solid 2.0.5, Leptos 0.8.23, React 19.3.1 (hooks) and Vue 3.5.47 (standard SFC). Run `20261209T023955Z-010363f1` passed the upstream keyed checks and all nine CPU cases for all five builds (45 result files). Existing three-build and vanilla results remain immutable, with raw downloads in history. That five-build matrix was initially published at `/performance`; its measurements remain in history when the expanded group is published. This supersedes the earlier only-two-reference preference below.


Toby selected Leptos and the latest stable SolidJS as the only primary references. The current pins are Solid 2.0.5 / @solidjs/web 2.0.5 / compiler plugin 2.0.4, and Leptos 0.8.23. The current adapters pass upstream keyed checks and all nine CPU cases alongside Gandr in run `20261209T014038Z-ad4773a6` (27 case/build results, three repetitions plus ten extra selection samples); older vanilla-JavaScript runs remain immutable but are archived rather than shown as current comparison tables. Published upstream entries still use Solid 2.0.0-rc.18 and Leptos 0.7.0; local current-release adapters must be identified explicitly.

## Target and initial blockers

The upstream benchmark specifies a table workload with 1,000/10,000-row creation, appending, partial updates, selection, removal, clearing and swapping. Its runner measures browser rendering and provides keyed conformance checks and JSON results. The initial integration should use its standard workload/protocol and a keyed Gandr entry, alongside selected reference implementations built/run on the same machine. Source: [upstream instructions and implementation requirements](https://github.com/krausest/js-framework-benchmark#readme).

The original [resumable keyed prototype](keyed-rendering.md) reserves eight specialized slots within 63 page fields. B062 adds a separate [experimental client collection profile](client-collections.md): one reusable template, runtime row admission, bounded UTF-8 strings, table markup, synchronous ordinary Goose helpers and owner draft updates. It runs the standard 1,000/10,000-row workloads without increasing static expansion. Its 20,000-row/256-byte bounds, lack of SSR/resumption/row-local state and incomplete ownership/recovery analysis remain explicit limitations. The default resumable backend is preserved.

Benchmark application logic belongs in GSX/Goose and the normal runtime, with the generic host supplying DOM operations. Avoid replacing the application with a bespoke JavaScript table renderer or benchmarking an isolated handwritten Goose DOM loop as if it represented our language. B010/B013 row updates and identity must remain representative of what application authors use.

## Delivered initial scope (historical vanilla harness phase)

1. [Pin](../../website/benchmarks/comparison-policy.json) upstream `c821254606a2450de0d90f5c95042ab4ab862e0b`, install only the server/driver, and build Gandr plus the upstream vanilla-JavaScript reference. The reviewed transport patch (now retained in the benchmark fork) uses configured ports, CDP pipes and an environment switch for the existing batching option. Runner startup rejects other tracked upstream changes. No workload, trace calculation, statistics or correctness assertion is patched. The primary-reference policy above subsequently replaces vanilla with version-pinned local Solid/Leptos adapters; see [reference sources and build notes](../../website/benchmarks/README.md).
2. [Compile the application](../../tests/fixtures/collections/table/App.gsx) through the shared Goose GSX src/compiler/AST and general [collection runtime](../../packages/runtime/collections/collections_runtime.goose). [Data helpers](../../tests/fixtures/collections/table/data.goose) are ordinary Goose. The bridge has mechanical browser capabilities, not a JavaScript table model. [Eighteen browser checks](../../results/collections-checks.json) include a separate schema/component, Unicode/escaping, identity, staging and invalid-draft tests. Per-row local signals remain unsupported in this profile; uncontrolled input identity is tested.
3. Gate measurements on upstream `isKeyed` for both entries, checking the output confirms each framework because an upstream connection-error path can still exit zero. Run the standard nine CPU cases with unchanged warmups/throttling/trace analysis. Count three produces three samples per case, plus the upstream ten additional select-row samples. Memory/startup/delivery-size suites are deferred to B063.
4. Run on demand (historical `scripts/run-framework-benchmark.py`) in unique working directories, optionally owning the server's startup/shutdown. Smoke mode uses upstream `--smoketest` and publishes no comparative timing JSON. CPU mode requires at least two samples; selected-case and longer/headful runs are supported. The supported driver is Puppeteer; no custom timing harness replaces the upstream measurements.
5. Retain raw JSON/traces/logs and provenance, validate every expected framework/case and statistics against its samples, and compile a GSX history/results page. Failed runs stay visible without comparative scores. [Fourteen publication checks](../../results/framework-benchmark-checks.json) cover incomplete matrices, invalid samples/statistics, changed artifacts, path escape, failed-run and smoke labels.

The first integration does not authorize unrelated backlog work or new decisions in the parked async/error-recovery discussion. B063 records additional benchmark coverage and profiling follow-ups.

## Results and provenance

Each finalized run under `results/framework-benchmark/runs/ID` has a manifest with timestamp, source hashes (this workspace has no Git revision), upstream revision, package lockfiles, framework versions, compiler hashes/build flags, browser version/binary hash/launch mode, CPU/RAM/OS/governors, starting system load, selected cases, driver case definitions, requested repetitions, batching/isolation and commands. Logs preserve browser flags, warnings and failures. Successful CPU runs retain the original upstream JSON schema and a separate validated site summary. Later runs also archive source/generated Goose and the built entry. Finalized runs are never overwritten by the runner; the site generator rejects changed artifact hashes. No signed provenance or full environment capture is claimed.

Comparisons require matching workload and environment. Publish measured metrics with units, sample counts and the upstream aggregation rules, preserving uncertainty and failed cases. Label quick smoke runs separately from longer comparison runs. Browser/Wasm startup and delivered Wasm/host/state bytes are useful supplemental metrics, but must remain distinct from the suite's existing score. Do not compare our local samples directly against unrelated official-machine numbers.

The first multi-sample run failed because Chrome's batched traces contained prior samples' mouse events in the 10,000-row case, affecting both entries. That failed attempt is retained. Subsequent runs disable batching through the upstream setting and start a fresh browser per sample; they preserve warmups and measurement code. Successful local runs are `20261208T223828Z-b8840967` and `20261208T224527Z-0c9f4e23`; the latter includes the updated bridge. Both cover all nine CPU cases in headless Chrome 149 on the same i9-14900HX development machine. Gandr is slower than the vanilla reference in these initial samples; they are diagnostic baselines, not a general performance claim. A separate `20261208T225226Z-5b48975b` smoke run verifies owned server startup/cleanup.

No scheduled automation, upstream submission, remote hosting destination or artifact service is selected. Defaults are on-demand, headless, shared-machine exploratory data. Headful runs require an available display. CPU/power/background workload are recorded, not controlled.

## Website publication

The filesystem-discovered [performance route](../../website/routes/benchmarks/(benchmarks).gsx) presents the latest complete configured comparison as one matrix, with version labels, sample counts and raw downloads. The [history route](../../website/routes/benchmarks/history.gsx) retains detailed statistics and earlier runs. History is emitted as deterministic, independently compiled static documents at `/benchmarks/history/page/N`, with at most eight runs per document; `/benchmarks/history` remains an alias for page one. This bounds each response while preserving every run and raw URL. Generated pages expose exact captured GSX source through their Source links, and the build emits hashes for source and compiled outputs for publication checks. Both use shared navigation/styles. Layout and table fragments live in [website/benchmarks](../../website/benchmarks). A build step embeds validated data into these GSX templates, then the ordinary Goose compiler generates native HTML. The page needs no browser Wasm. Generated data/modules live under `build/benchmark-site`; result inputs participate in the route's cache key. Custom router test builds do not rewrite the project site's data index.

The native server exposes exact generated URLs for manifests and original per-case JSON, with JSON MIME types and no request-path-to-filesystem mapping. Traces, logs, source bundles and entry snapshots remain in local run directories; large-file remote hosting is not implemented. The page shows median, mean, standard deviation and sample count, links raw JSON and preserves failure/smoke history. Only passed, complete CPU matrices get comparison tables. Publishing locally is separate from official upstream inclusion.

```sh
python3 scripts/setup-framework-benchmark.py
python3 scripts/run-framework-benchmark.py --mode smoke
python3 scripts/run-framework-benchmark.py --mode cpu --count 15
# Optional: --cases 01_run1k 07_create10k, --chrome /absolute/path, --headful
python3 scripts/check-framework-benchmark.py
python3 scripts/build-reactor.py
make run
```

The runner owns port 5591 unless `--reuse-server` is explicit; CDP uses pipes. Configured reserved Chrome/driver settings are 5592/5593. After recording a run, rebuild/restart the native server to publish the updated snapshot at [the local performance page](http://localhost:5575/performance) and [results history](http://localhost:5575/benchmarks). Ordinary correctness tests never start the lengthy performance suite. For standalone collection tests, first serve the pinned upstream app with `PORT=5591 npm start` from `.tools/js-framework-benchmark/server`, then `npm run test:collections`.

Relevant existing work: [keyed rendering](keyed-rendering.md), B009/B010/B012/B013 for authoring/runtime prerequisites, B029 for delivery size, B032 for compile feedback and B033 for broader framework/agent comparisons. This benchmark measures client table operations; it does not replace async/server/streaming/agent-authoring evaluation.

## First collection performance pass

B067 batches fresh rows in groups of at most 128 without changing application source. Run `20261209T051631Z-0703dd76` passed all six keyed gates and 54 CPU measurements; the performance page now selects it. Creation/append improved substantially; swap/removal were slightly slower in the small sample. [Investigation, full before/after table and follow-up options](collection-performance.md). Twenty collection correctness checks pass in Chrome/Firefox.

## Cached-template follow-up

B068 replaces regenerated fresh-row HTML with a cached static DOM template, compiler-generated binding locations and bounded dynamic-value packets. Run `20261209T060710Z-ff21dc70` passed all six keyed gates and 54 CPU measurements; it is the new complete performance matrix. Versus B067, create 1k fell 50.5→42.7 ms, replace 1k 59.2→47.5 ms, create 10k 570.4→522.2 ms and clear 1k 36.6→21.5 ms. Update/swap totals were slightly higher with lower script and higher paint medians. Twenty-six collection checks pass. [Protocol, cost and full comparison](collection-templates.md).

## Interrupted and focused runs

B070 adds atomic checkpoint metadata and SIGTERM finalization/owned-server cleanup. The interrupted pre-checkpoint attempt `20261209T070012Z-fccb903b` remains failed with unavailable environment fields explicitly labeled; `20261209T071449Z-9d24d5b3` is the intentional interruption test. The seven-sample focused run `20261209T071503Z-ddc8c59a` passed 12 case/build results but does not replace the complete performance matrix. [Removal experiment and evidence](collection-removal.md). The checker now verifies this selected-case publication boundary.

## Bulk removal result

B070 passed the focused clear/replace comparison, full run `20261209T072023Z-7480794f` and single-row-removal recheck `20261209T073321Z-047ffba9`. These initial timings were affected by other workloads and remain exploratory history. The later matched quiet comparison measured clear at 21.6→16.3 ms; other differences were small and mixed. Thirty-six collection checks and fourteen publication gates pass. The main table uses the separate quiet six-framework run listed above; focused and matched experiments remain separate. [Ownership guard, static-sibling preservation, all attempts and cost](collection-removal.md).

## Quiet archived-build comparisons

Toby confirmed on December 9 that background workloads were stopped. `--quiet-machine` records that report without claiming CPU/power isolation. `--compare-runs BEFORE AFTER` verifies passed archives on the pinned upstream revision, checks identical benchmark application/helper sources, and runs their exact renderer files under temporary discovery labels. It archives each original manifest/source zip and the measured entry; only package discovery labels differ. Default six-framework behavior is unchanged. Comparison groups remain separate from the main six-framework table. The same upstream keyed gates, CPU workloads, warmups, throttling, trace calculations and raw-statistic validation apply.

## Collection refresh and copy reduction

B072–B074 add conservative row-binding dependencies, eligible old/new key routing, cached root/row binding metadata (client ABI format 4), owned buffer rotation, borrowed record reads and an unchanged-key reconciliation bypass. The final six-framework run and separate matched results are identified above. The interrupted recheck `20261209T091410Z-a182a739` is retained as failed after the environment restart; its retry completed with an owned server. Selection improved; other results do not establish general speedups. [Measured costs, limitations and all attempts](collection-refresh.md).

## Focused bookkeeping and delivery sizes

B076 profiles and reduces validation/index/snapshot work, measured only against prior Gandr after Toby clarified iteration scope. The complete runtime matrix remains unchanged for a later full refresh. Fifteen publication checks enforce separate run groups. B077 adds raw/gzip Wasm and supporting-JS sizes from existing Gandr/Leptos artifacts, with build IDs and exclusions; it does not rerun reference builds or timings. [Results and limitations](collection-bookkeeping.md). B032 records a future compile-time comparison.

## General dirty-row refresh

B078 adds semantic row discovery with a dense-list fallback. Final Goose-only smoke `20261209T214100Z-e8e5f2d2` passes all nine workloads; reversed-order matched run `20261209T214153Z-d5e435a3` measures update script 3.3→2.1 ms with total unchanged at 23.2 ms. Sparse/no-op Node diagnostics and dense tradeoffs stay separate from upstream browser scores. The complete six-framework matrix remains `20261209T090313Z-4d338aa2`; current delivery sizes use the final saved Goose artifact and the existing Leptos artifact. [All attempts, correctness and limits](collection-dirty.md).

## Benchmark presentation refinement and candidate additions — December 13

Only Gandr displays a relative slowdown, below its rank in the adjacent rank
column: “X% slower than <framework>”. The baseline is the fastest displayed
unrounded median for the same operation; ties name all fastest builds. Gandr
leading shows Fastest/Tied fastest, and a zero baseline is explicit. Other cells
show only durations/raw links. Framework headers separate the name and a smaller
version line. Existing saved measurements and provenance remain unchanged.

Expansion research is discussion only: upstream keyed entries exist for
[vanillajs](https://github.com/krausest/js-framework-benchmark/tree/master/frameworks/keyed/vanillajs),
[Vue Vapor](https://github.com/krausest/js-framework-benchmark/tree/master/frameworks/keyed/vue-vapor),
[Dioxus](https://github.com/krausest/js-framework-benchmark/tree/master/frameworks/keyed/dioxus),
[Marko](https://github.com/krausest/js-framework-benchmark/tree/master/frameworks/keyed/marko)
and [Angular signals/zoneless](https://github.com/krausest/js-framework-benchmark/tree/master/frameworks/keyed/angular-cf-signals-nozone).
Vanilla supplies a direct-DOM baseline; Vue Vapor adds a compiler/no-VDOM variant
alongside standard Vue; Dioxus adds a Rust/Wasm comparison beyond Leptos; Marko
is an optimizing-compiler comparison with relevant streaming/resumption design;
Angular adds a mainstream signals-based variant. The DOM benchmark would not
measure their SSR/streaming capabilities. Proposed first choices are Vanilla,
Vue Vapor and Dioxus, then Marko. No new adapter/version pins or comparison runs
are authorized merely by listing candidates. A later approved expansion needs
validated keyed builds and a fresh matched local comparison, with separately
saved Wasm/delivery artifacts for new Wasm entries. Do not copy upstream scores
into the current local matrix or infer current framework performance from old
entries. Historical vanilla experiments remain archived pending an explicit
baseline addition.


Toby subsequently selected Vanilla JS, Vue Vapor, Dioxus and Marko, excluding
Angular, then explicitly deferred implementation/timing until the machine can
be freed. This is B144 on the burndown. No reference pins, adapters or published
scores changed as part of recording that decision.
