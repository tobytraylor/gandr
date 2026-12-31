# Website build timing — December 17

The initial baseline clean build took **365.28 seconds**. Packaging and relocated startup
brought the total to **366.71 seconds (6 minutes 7 seconds)**. The result served
both health and the landing page from an unrelated working directory.

This measures the **native developer-preview website bundle**, not all
release validation or deployment to a cloud provider. The final host build uses
`--debug`. The example-bootstrap mode intentionally makes no per-example browser
receipt verification claims. Full browser verification and strict publication
gates are additional work and are not included in this timing.

## Scope and reproduction

The run used an isolated source copy with initially absent `build/` and an empty
private `GOOSE_HOME`. Pinned native Goose v2026.5, direct-Wasm Goose v2026.5-2,
Node test dependencies, native C/libuv/SQLite prerequisites and existing
historical benchmark inputs were already available. Download/installation time
is excluded. Preparing the isolated copy took 52.86 seconds separately; that is
measurement setup, not a normal website build stage. No OS cache flush, CPU
isolation or quiet-machine confirmation was performed. These are one-run
observations with Python subprocess timing instrumentation, not benchmark
confidence intervals.

The timed commands, inside the isolated source root, were:

```sh
python3 website/build.py --bootstrap-examples --sync-docs
python3 scripts/package-dist.py --out build/deploy
```

The driver then launched `build/deploy/run 5590` from `/tmp`, waited for a valid
health response, checked the landing page and stopped its own process. Native
dependency environment values came from the existing pinned SQLite dependency
metadata. Main localhost:5575 remained healthy with its executable unchanged.

## Breakdown

The rows below are disjoint; nested child timings are not counted twice.

| Stage | Seconds | Share of total |
| --- | ---: | ---: |
| GSX compilation for 258 pages | 149.24 | 40.7% |
| Final native website executable | 107.72 | 29.4% |
| Outer example builders and tool prerequisites | 44.19 | 12.0% |
| Inner examples, documentation checks and metadata preparation | 52.85 | 14.4% |
| Site orchestration outside subprocesses | 2.01 | 0.5% |
| SDK bundle and download packaging | 6.45 | 1.8% |
| 173 interactive-page Wasm compiler invocations | 2.70 | 0.7% |
| Legacy Wasm, prerequisite check and outer orchestration | 0.11 | <0.1% |
| Deployment packaging | 0.70 | 0.2% |
| Relocated startup to healthy | 0.73 | 0.2% |

Small rounding/timer boundaries account for the difference between the sum and
366.7077 seconds. The cold bundle contained 975 manifest-listed files plus the
manifest. Maximum reported child RSS was approximately 5.25 GiB; this is the
largest child process, not aggregate process-tree memory.

## What is expensive

- **Pages compile sequentially.** Their GSX launcher invocations total 149.24
  seconds. Documentation, samples and extension pages include the shared
  generated example catalog (2,170,203 bytes in this run), so many invocations
  parse shared example definitions again. Native Goose does not rebuild the
  Gandr compiler for each page: its bootstrap cache is active.
- **The final host is one large native compilation.** Goose produced a
  131,299,200-byte C translation unit for the combined website host. Its
  `goose build --debug` command took 107.72 seconds, including C generation,
  native compilation and linking. The current instrumentation does not split
  those internal stages. GCC's `cc1` was observed using one CPU and about
  5.2 GiB RSS while compiling it.
- **Building the site includes substantial verification and demo work.** For
  example, executable documentation took 8.81 seconds, a public-assets sample
  application build 6.98 seconds, and async-dependency proofs 4.05 seconds.
  Fourteen identical builder commands occurred at both orchestration levels;
  their later calls totaled 10.02 seconds. Different `--profile` arguments are
  not counted as duplicates. This is an opportunity to coordinate tasks, not
  proof that every repeated command can simply be deleted.
- **Browser Wasm is a small part of this build.** The 173 page compilations
  totaled 2.70 seconds. This uses the pinned direct-Wasm backend; it is not the
  native C compilation path. Packaging itself is also inexpensive.

A separate warm follow-up compiled the same documentation page three times
through the launcher and directly through `build/gsxc`. Median times were
0.665 and 0.594 seconds respectively. This small attribution probe suggests
launcher overhead is secondary to page compilation for that page; it is not a
whole-site speedup estimate and is excluded from the clean-run total.

## Follow-up priorities under B045

1. Coordinate example targets and their caches across the outer and inner
   builds; preserve required checks and exact source/artifact provenance.
2. Reduce repeated shared-example parsing through dependency-specific includes
   or reusable parsed inputs; investigate bounded parallel page compilation
   with isolated outputs and source-change guards.
3. Profile the final large native translation unit, then evaluate generated
   module/data organization and static-content packaging before changing the
   upstream compiler model.

No build optimization was implemented as part of this measurement. A warm
whole-site rebuild and strict-publication total remain unmeasured here.

## Deployment issue found and fixed

The old distribution allowlist omitted newer runtime inputs and download
archives, so a packaged executable could fail during startup. The packager now
includes the auth registry, streaming clients, reveal stylesheet, error review,
manifest-selected SDK assets and source-sample archives. SDK assets retain
byte-count/hash checks, and retained older SDK directories are not copied
indiscriminately. Output guards also protect the download input directories.

The isolated cold bundle started successfully. After the timing run, the
focused `tests/distribution.py --smoke` proof also passed against the canonical
build, including file hashes, relocated startup, editor/SDK download hashes,
assets and private/retired-route exclusions. This does not imply production
readiness or remove the native platform/libuv/SQLite dependencies.

Raw evidence is under `build/build-latency-dec17`: `run.json`, `summary.json`,
`trace/*.jsonl`, build/package/startup logs, `page-probe.json`,
`distribution-regression.log`, `source-integrity.json` and
`main-integrity.json`. `--sync-docs` changed only four generated import paths
in the isolated async-dispatch article to match the isolated source root;
there were no unexpected copied-source changes. No historical `results/`
inputs, dependency pins, main listener or Git metadata were modified.

## Follow-up: profiling the two largest stages

The follow-up used the same isolated source/output tree. Timing hooks were
inserted only in its compiler copy, then restored; instrumented source and
binaries remain with the reports. No normal compiler/build settings or running
website were changed. Runs were sequential, with no quiet-machine or statistical
confidence claim. They do not replace the original 366.71s clean-build result.

### Page compilation

Three repeated compilations per page split time into module loading/parsing,
source/schema hashing, lowering, emission and output. Representative Learn and
Reference pages spent approximately 330ms in module loading and 180ms hashing,
versus 7ms lowering and well under 1ms in each code emitter. The shared catalog
was read/normalized/validated twice by the current module loader; those phases
also include raw-source hashing. These measurements do not isolate disk I/O
from the processing performed by `load_source`.

The compiler executable was built with native C `-O0 -g`. A private trial
compiled the **same generated compiler C** with `-O2 -g`, retaining
`#define GS_DEBUG 1` and the existing debug runtime object. This avoids treating
removal of compiler checks as the optimization. The native application target
was not changed to an optimized/release build.

| Page | Original median | Checked optimized compiler | Reduction |
| --- | ---: | ---: | ---: |
| Landing | 32.1ms | 23.0ms | 28% |
| Learn introduction | 550.5ms | 141.9ms | 74% |
| Effect reference | 542.8ms | 131.5ms | 76% |

All three generated artifacts (model, client and manifest) were byte-identical
for every trial. These are direct compiler timings, excluding shell/bootstrap
overhead. The comparison uses sequential three-sample groups, not randomized
alternating runs. It does not establish a whole-site speedup or broad compiler
equivalence on malformed/unsupported inputs.

Producing the optimized instrumented compiler C executable took 18.95s, whereas
building the original instrumented compiler through Goose took 3.26s. Those are
different build scopes but expose the first-build tradeoff. A cached/prebuilt
tool amortizes it. The next B045 increment should choose a reproducible,
platform-compatible checked/optimized tool build, qualify supported profiles
and diagnostics, and measure a real page build. Do not silently drop `--debug`
and assume equivalent internal checks. Further opportunities are dependency-
specific catalog includes and avoiding duplicate source processing; provenance
hashes and source-change guards must remain valid.

### Final native server

`goose build --debug --dry-run --stats` processed 809 files and 10,597
declarations, reporting 13,523 specializations and the same 131,299,200-byte C
file. That command took 17.44s for frontend/C-generation and dry-run planning;
it does not include executing the printed C/link/native-sidecar commands.

Replaying the exact generated C/link command with GCC `-ftime-report` took
130.69s. GCC reported 39.26s parsing and 78.27s backend optimization/generation
(the backend phase name applies even at `-O0`), with 118.38s in its `cc1` total.
The rest includes assembler/linker/process work. This instrumented warm replay
is slower than the earlier full 107.72s native stage, so these are attribution
observations, not an improved baseline or additive pieces of the earlier run.

A sequential replay changing only `-g` to `-g0` took 123.86s, retaining
`GS_DEBUG` runtime checks. The modest observed difference does not justify
prioritizing removal of debug information. Both variants and the original cold
binary passed health and served identical bytes for four representative pages.
This is a native HTTP smoke, not a browser/runtime conformance suite.

The symbol inventory provides a more useful target: generated route `html`
functions occupy 49,215,045 bytes, and other `html` functions 2,335,746 bytes,
out of 58,673,980 code-symbol bytes: **87.86%**. That measures this unoptimized
executable's symbol sizes, not CPU time. A generated-source line inventory
found 586,767 literal `out.append(...)` statements in the 258 page renderers;
541,198 occur as additional members of adjacent literal runs. This is a
diagnostic count, not an implemented transformation or estimated speedup.

The next native-side experiment should coalesce static HTML during structured
compiler lowering/emission, preserving dynamic/control boundaries, escaping,
node IDs and exact output. A production implementation should not rewrite
generated Goose with a regex. Measure generated C size, native build time and
runtime behavior after that bounded change before undertaking upstream
translation-unit redesign.

### Community reuse review

Both [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were consulted again.
Actual pinned source/CLI/native sidecars and Apache-2.0 licenses were inspected:

- [goose-pprof](https://github.com/SorinS/goose-profiler), revision
  `e4df4ab1b640a9457c80c317387e5bee8e73afcf`: `record`, `top`, `tree`, folded
  and speedscope reports. Its wrapper adds a native C sampler and frame-pointer
  flags to standalone optimized Goose programs, using `gslib.sys.process`.
  Reuse it for broader function sampling after compatibility qualification;
  phase timing here only needed existing stdlib clocks and GCC reports.
- [Clutch](https://github.com/Lemon4ksan/clutch), revision
  `875f60c7eca2d08bbe687bb1532380c90d6fb0af`: a C-compiler wrapper, namespace/
  byte-budget sharder, object cache and `bloat --from-c` report. Its actual
  partition/argument code and C11 process/filesystem sidecar were reviewed.
  Upstream documents Goose v2026.5+ and Linux support. Test it as an optional
  contributor build experiment before building an equivalent sharder; native
  sidecars, external visibility, generated constants, debug checks and exact
  deployment behavior still require Gandr qualification. No local compile,
  conformance proof, performance gain or adoption is claimed for either tool.

Follow-up evidence lives under `build/build-latency-dec17/deep/`:
`page-profile.json`, `page-profile-optimized.json`, `compiler-comparison.json`,
`native-profile.json`, GCC logs, `native-smoke.json`, `native-symbol-sizes.json`,
`static-append-inventory.json`, pinned community source review and
`restored-private-sources.json`. Worktree experience is recorded separately in
[agent-workspaces.md](agent-workspaces.md#observed-use-during-the-december-17-long-run).

## Implemented: static HTML merging — December17

The first optimization is now implemented in the Goose compiler's lowering and
emission. It combines adjacent literal bytes, with explicit dynamic-statement
and captured subtree barriers. Constants remain embedded; no external template
files, runtime asset requests or compiler executable optimization were added.
[Implementation and checks](static-html-emission.md). B045 remains partial.

A fresh isolated build with empty generated outputs and native cache used the
same pinned installed toolchains/native dependencies and historical input bytes.
This time the prior private read-only historical input copy was linked instead
of copying another7.6GiB. Setup was excluded in both runs. There was no OS cache
flush, CPU isolation or quiet-machine confirmation; these are observed sequential
before/after runs, not repeated benchmark distributions. The source snapshots
are retained; generated compilation examples/documentation also reflect the new
emission. Both builds discover258 routes and126 source-backed examples.

| Metric | Baseline | With literal merging | Observed reduction |
| --- | ---: | ---: | ---: |
| Generated native C |131,299,200 bytes|54,990,919 bytes|58.1%|
| Native website executable build |107.72s|34.21s|68.2%|
| Page GSX compilation |149.24s|149.02s|0.2%|
| Clean build/package/healthy startup |366.71s (6m7s)|284.75s (4m45s)|22.3%|
| Maximum individual child RSS |5.25GiB|1.97GiB|62.4%|

The measurements support the intended native code-volume reduction. Page parsing
and hashing are still the largest stage. The earlier checked/optimized compiler
executable trial has **not** been incorporated into this comparison or normal
bootstrap settings. A whole-site measurement of that separate optimization is
still pending. Maximum child RSS is not simultaneous process-tree memory.

Focused checks pass: exact before/after native fixture HTML/state/client/manifest;
actual Wasm renderer bytes; escaping, conditional-child, Loading, Reveal and
composed error-boundary native/Wasm checks; boundary native sanitizer checks;
six keyed native event sequences against the old renderer; Chromium and Firefox
landing resumption without initial rewrites, counter/memo/reset, and Learn/
Reference activation. Full regression/strict all-example receipt publication
was not run. Both isolated bundles start from an unrelated working directory.
The main5575 listener remains the previous, healthy executable; no private build
outputs were copied over it. Generated-source Markdown excerpts in the authored
documentation were synchronized against the canonical root compiler outputs.

Evidence: `build/static-html-dec17/comparison.json`, `run.json`, `summary.json`,
`trace/`, native/Wasm focused logs, `keyed-before-after.json`, `browser-checks.json`
and `synced-documentation.json`. The new compiler fixture test is included in
the normal test runner and available through `npm test -- --static-html-only`.

## Checked compiler, selected includes and page workers — December17

A fresh isolated build with these three changes took **160.31 seconds (2m40s)**,
versus **283.67 seconds (4m43s)** after static-HTML coalescing: **43.5% shorter**.
Both snapshots build 258 routes and 126 source-backed examples. This is one
observed pair, not a quiet-machine performance guarantee. Installed toolchains
and dependencies remain prerequisites; the new run includes the longer cold
checked-O2 compiler bootstrap. The full release/browser publication suite is not
part of this build measurement.

The new path builds `gsxc` with C-O2 while retaining Goose checks and debug
symbols, supplies only selected generated example modules to each page, and
runs up to four independent page compiler processes. Application target flags
are unchanged. No static HTML is moved to external runtime template resources.

| Current stage | Seconds |
| --- | ---: |
| Outer examples and tool prerequisites | 58.68 |
| Inner preparation, include planning and routing publication | 54.68 |
| Parallel GSX and browser-Wasm page stage, wall time | 2.25 |
| Combined native website host | 37.33 |
| Remaining SDK/legacy assets/outer orchestration | 7.37 |

The page stage launched 258 GSX and 173 browser-Wasm compilations. Their child
elapsed times overlap: 6.58 and 1.65 seconds summed respectively, so those totals
must not be added to the wall-time table. The native C translation unit remains
embedded and is 55,008,964 bytes, close to the prior 54,990,919-byte result.

Packaging took another 0.48 seconds. Relocated startup passed separately in
0.78 seconds after the initial restricted runner rejected socket creation. It
was not a single uninterrupted clean-to-healthy interval; raw failed and resumed
startup logs are retained. The successful clean-build and package phase timings
are unaffected by that startup restriction.

A separate same-input comparison rebuilt all 258 pages in the same output
paths: serial page work took 7.17 seconds and four workers 2.07 seconds. All 947
model/client/manifest/Wasm artifacts matched exactly. This excludes prerequisite
and include-planning time. A subsequent normal site build reused all 258 page
caches; cache validation/page orchestration took 0.78 seconds, while the whole
inner builder still took 44.47 seconds because it reruns example/proof preparation.
The next useful profiling target is shared prerequisite work and duplicate
verification/build stages, before internal compiler threading.

Qualification also includes 17 bootstrap checks, nine launcher contracts with
checked-profile/C-compiler invalidation, compiler diagnostics/LSP/modules/static
HTML, generated-module partition/selection/provenance, cache/failure/cancellation,
eight Chromium/Firefox landing/docs/player observations, and 23 actual installed
SDK command checks with no Python/Node in the consumer PATH. Full-suite and strict
all-example publication claims are intentionally excluded. Main5575 remains the
previous healthy binary; the private deploy bundle was tested on5590 and stopped.

Raw source snapshots, failed attempts, logs and reports:
`build/example-includes-dec17/{summary.json,final-run.json,startup-proof.json,
browser-checks.json,all-pages-1-proof.json,all-pages-4-proof.json,warm-report.json,
integrity.json,main-integrity.json}` and
`build/compiler-opt-dec17/{qualification.json,installed-sdk.log}`. The separate
installer proof is `build/sdk-install-proof/report.json`; it uses two version
fixtures containing the current binaries, not two historical SDK releases.

## Website prerequisite coordination — B045 follow-up

The website's14 exact duplicate prerequisite commands now execute once per outer
build invocation. One shared contract registry owns their script paths and public/
private output closure. An inherited per-invocation session verifies command,
cwd, selected compiler/stdlib bytes, supported environment controls, authored
source and output hashes before reuse. Standalone page builders still prepare
their own prerequisites; distinct proof commands remain independent.

An isolated cold candidate build took **149.75 seconds**, compared with the prior
**160.31-second** observation (10.56 seconds /6.6% shorter). This is a single
uncontrolled comparison with installed prerequisites, not a confidence interval.
Trace data directly confirms each of the14 commands ran once, versus twice in
the prior build. Hash/coordination work remains part of the observed time.

The timed cold candidate preceded the final compatibility-launcher import-path
correction and additive source-provenance declaration. A complete build through
`scripts/build-reactor.py` then verified the final source, packaging and14-stage
single execution using existing outputs/caches in118.58 seconds; that number is
not a second cold comparison. It reused all258 page outputs. The new helper is
included in the compiler's verification input plans, so stale proof inputs reject.

Final native bundle startup and14 Chromium/Firefox observations passed on5590:
landing counter/memo/reset, documentation/source/preview behavior, reused UI
Wasm/CSS, nested draft updates and async choice resumption/refresh. Focused real
process checks cover invalidation, required output omission, tool bytes/symlinks,
mid-command source changes, different command arguments/cwd, fresh invocation
identities and compatibility entry imports. Existing module-cache and parallel
page tests pass. Main5575 and149 historical evidence files remain unchanged.
No full suite, strict all-example publication or other-framework timing run was
performed. The persistent follow-up is recorded below.

Evidence: `build/website-coordination-dec17/{proposal.json,accepted-source.json,
run.json,final-run.json,summary.json,browser-checks.json}` and the retained build,
focused-test, compatibility, browser and subprocess-trace logs. The worker used a
seeded disposable Git worktree, left its changes uncommitted, and the coordinator
accepted a reviewed source-only delta; private generated outputs were not copied
into canonical build directories.

## Persistent website prerequisites — B045 follow-up

The same14 contracts now use the existing content-verified stage cache across
separate website builds, including standalone page builds. Generated directory
inventories and executable bits, required public Wasm/CSS, authored inputs,
selected native/Wasm/Node/C tools, environment controls, commands and working
directory govern reuse. SQLite header/library discovery is required before the
database stage can persist. `--rebuild-prerequisites` requests fresh execution
without duplicating that execution inside one outer build.

An isolated complete build from absent generated outputs took **156.31 seconds**
with dependencies already installed. It built all258 pages and executed each of
the14 shared commands once. Two subsequent standalone page builds took
**47.21 seconds** and **50.94 seconds**. Both reused all258 pages. The first repeat
reused13 prerequisites and primed the database cache after initial dependency
discovery; the second reused all14 and launched none of those shared commands.

These are different build scopes, not a cold/warm full-build speedup ratio. Nor
do they demonstrate a wall-time improvement over the earlier44.47-second warm
page-build observation: other preparation/proof work still runs, and cache
hashing adds work. The confirmed result is fewer repeated commands with checked
artifact reuse. Finer dependency sets and remaining preparation costs need
profiling before further speed claims.

The first packaged bundle's279 public assets and28 browser bridge files remain
byte-identical after both repeats. Relocated native startup and14 real
Chromium/Firefox observations passed on5590, including counter/memo/reset,
documentation Code/Preview, shared UI assets, nested draft and async choice.
Thirty focused real-process cache observations pass, alongside the existing
generic native/Wasm cache, coordination, module-cache and parallel-page tests.
No full suite, strict all-example receipt refresh, quiet-machine timing claim or
main5575 promotion is included.

Evidence: `build/website-persistent-dec17/{summary.json,run.json,
persistent-proof.json,browser-checks.json,integrity.json}`, retained first/second/
third build logs and subprocess traces. B045 remains partial for the broader
consumer/compiler dependency graph and other uncached stages.


## Shared native build/watch baseline — December18

B032/B045 now have a baseline for the shared Goose-written builder after the
website source-producer migration. These are diagnostic observations, without
quiet-machine confirmation, CPU isolation or OS-cache flushing. The usual5575
website/watch services remained running. No reference frameworks or published
runtime rankings were rebuilt. Full regression/receipt refresh was not run.

Two separate fixtures use the installed content-identified SDK and the same
public build/watch commands: a12-route counter application, and a frozen copy of
the website's compiler-ready inputs. The latter includes259routes and prepared
native demos/assets. SDK setup, documentation extraction, demo verification,
source snapshot copying, distribution packaging and deployment are excluded.
Therefore its cold time is **not** a new end-to-end clean website/deploy timing.

Cold means absent application compiler outputs and an empty project-private
Goose cache; prepared source/data dependencies and installed tools remain.
Cold has one sample; the other rows show medians of three samples.

| Operation |12-route app |259-route website input snapshot |
| --- | ---: | ---: |
| Cold build |2.72s |48.56s |
| Unchanged build |0.52s |1.97s |
| One-page edit/build |1.17s |37.99s |
| Shared dependency edit/build |1.22s |49.39s |
| Watch edit to served updated HTML |1.52s |41.75s |

The app's imported helper is used by four pages: changing it rebuilt exactly4
and preserved the other8. A one-page edit rebuilt1and preserved11. In the
website fixture a Markdown edit rebuilt1and preserved258; the shared input is
the globally included component file, so changing it rebuilds all259pages.
Preservation checks compare actual generated model/client/manifest/Wasm bytes
and modification times. Each measured build checks real ELF/Wasm artifacts;
selected native HTTP responses verify updated visible values/content. Watch
samples verify publication and changed served HTML, excluding browser reload.

### Where the time goes

The website cold trace spent about9.0s compiling GSX,2.8s building browser Wasm,
and36.1s rebuilding/validating the native host. A one-page build retained nearly
all page outputs but still spent approximately36s on the complete native stage.
This is Goose processing, C compilation, assembly/linking and final validation;
it must not be described as36seconds of linking alone.

Read-only50ms process sampling captured four complete later native rebuilds.
They observed approximately4.5–4.7s before GCC and31.1–32.4s in its driver.
GCC's C frontend consumed about26–28CPU-seconds. The largest sampled frontend
RSS was about2.05GiB; Goose's sampled peak was about1.18GiB. These are individual
process observations, not aggregate process-tree memory or precise substage
bounds. The observed application C flags were `-O0 -g`; runtime checks remained
on. Tool/SDK versions and byte hashes are recorded in the raw report.

The generated baseline C was approximately56.7MB/1.27million lines. Static
string declarations, including adjacent continuation literals, accounted for
about10.6MB. This is an observation of the baseline C during the run, not an
archived hash for every intermediate C revision. Most of the unit is additional
generated code/types/support; investigate the representation before assuming
external text assets alone would remove the native build cost.

Unchanged website builds spent about0.92s on GSX cache/dependency validation,
0.28s on Wasm cache validation,0.30s calculating native inputs and0.22s validating
the saved native output. Tool capture/final validation add about0.14s inside the
site helper. These helper timings are nested within the CLI's site-build phase;
do not add both sets together. Route discovery was about3ms and route emission
about20ms, so removing their second pass is currently a low-value priority.

### Isolated Goose inlining probe

A separate one-run native experiment reduced **Goose function inlining** using
its supported `-O0` option. It retained `--debug`, the same C compiler/default
C flags and the same source/models. This is distinct from changing GCC's
optimization level or the deferred release `-O2`/`-O3` study.

The direct native command took31.34s and generated46.5MBof C. Eight synchronous
HTTP bodies, including an interactive initial image and Source, matched the
baseline byte-for-byte; the generated `GS_DEBUG 1` directive was verified. Its
ELF was36.47MB versus40.31MB for the baseline. This is a pilot with no runtime
throughput/conformance study; **no default flags were changed**. An initial
verification harness inspected too little of the C header; that failed attempt
was retained and corrected verification passed.

### Reproduce and next work

The contributor-only [profiling driver](../../scripts/profiling/shared_builds.py)
uses standard-library process/timing capture and existing native phase traces.
It requires an already prepared website source project for the website fixture.
It refuses an existing output directory, preserves logs/failures, checks SDK
identity afterward and stops only its owned5590listeners/process groups.

```sh
python3 scripts/package-tool-dist.py
python3 scripts/profiling/shared_builds.py \
  --out build/shared-build-profile/my-run --fixture all
```

Use `--fixture app` to measure only the small routed app. Python is contributor
measurement tooling; installed app builds still do not require it or Node.
The read-only Linux child sampler is
[observe_native.py](../../scripts/profiling/observe_native.py).

Raw evidence is under `build/shared-build-profile/20261218-baseline`: report.json,
analysis.json, driver.py, per-case logs/artifact hashes, frozen input snapshots,
watch observations and native-process-samples.json. The initial pilot remains
separate under20261218-app. All generated evidence stays outside results/.

Earlier B045 candidate (before the subsequent B333/B328 integration):
deduplicate repeated shared-file and known-dependency hashes
within native build/watch validation while keeping independent fresh publication
checks and backdated/concurrent-change rejection. The2s unchanged website build
and roughly1.2s watch detection/debounce are the bounded opportunities here.
B333 remains the main larger edit-time opportunity; its isolated two-route
prototype is now verified, with full-site integration pending (see below). B328
batch/resident parsing addresses a different cost, and B334 release flags remain
separate. This increment measures and prioritizes; it does not implement those
changes or certify complete B032 coverage.


### B333 route-module feasibility proof (historical checkpoint)

This section records the initial prototype. Normal filesystem-site integration
and resident page batches subsequently landed under B333/B328; see the
[current module contract](native-route-modules.md) and
[resident compiler contract](resident-compiler.md). The measurements below
retain their original scope.

The [two-route proof](native-route-modules.md) keeps the native host and other
route unchanged across a real GSX/Wasm/native module replacement. Eleven focused
checks pass, including an old async HTTP stream finishing after new requests see
the replacement. Final tiny-fixture edit→new HTTP response1.124s; unchanged route
reuse0.00077s. These are different inputs from the259-route website, so no website
speedup or normal-watch improvement is claimed yet. The main website and installed
builder have not migrated. Retained runtimes consume additional resident and
virtual memory, with LIFO shutdown and sixteen-generation prototype limit.
Full dependency closure, representative large-route measurement and shared native
builder integration are the next B333 increment. Evidence stays under
build/native-route-modules/20261218T114545Z, outside immutable historical results.

## December18 follow-up inventory

B333 keeps the routed native host alive; B328 shares parsed GSX across jobs and
watch cycles. Focused scope/evidence live in [native-route-modules.md](native-route-modules.md)
and [resident-compiler.md](resident-compiler.md). The next optimization research
is durable in B335–B341: repeated hashing, exact native host closure, external
captured Source data, cold library builds, disk retention, resident cache/memory/
scheduling and minimal-root evaluation. Related B326/B334 cover bounded parallel
builds and application release optimization flags. General async module ABI is
still B004/B020, not a performance shortcut. None of these queued ideas changes
current application semantics or authorizes benchmark publication.

## Route distribution — December22

A private profile of the frozen 491-route B343 website captured every route's
GSX and native page-library stages. Native libraries were newly built through
the existing serial builder, with installed tool caches warm. No quiet-machine
or CPU-isolation claim applies. GSX cold-stage observations came from a separate
attempt; they must not be added to the native stage as an end-to-end wall time.
The local 5575 listener and its existing outputs were left unchanged.

The largest non-overlapping groups in the native stage were:

| Route group | Routes | Native stage total |
| --- | ---: | ---: |
| `/learn/examples` | 200 | 161.36s |
| `/roadmap` | 120 | 85.61s |
| `/demos` | 41 | 32.82s |
| `/reference` | 35 | 26.27s |
| `/learn/concepts` | 26 | 25.53s |
| `/learn/building` | 20 | 20.38s |

The complete native stage summed to 393.965 seconds. Individual native-stage outliers
were modest: `/learn/concepts/loading` at 1.172 seconds,
`/learn/contributing/api-links` at 1.163 seconds, and
`/learn/concepts/async-dispatch` at 1.153 seconds. Page count dominates section cost;
there is no single route consuming a large fraction of the total.

The initial grouped-unit prototype admits static synchronous routes without
state, events, effects or imported packages. Its dry plan groups 202 routes;
it does not yet combine the interactive source viewers that dominate
`/learn/examples`. Parallel native workers also apply to singleton routes.
Consider broader compatible synchronous grouping only after preserving
per-route state images, package/global ownership and request isolation with
focused proof. This is a follow-up evaluation, not a qualified capability or a
measured speedup of the new builder.

Evidence: `build/dec22-route-profile/route-profile.json`,
`route-timings.jsonl`, `section-aggregates.json` and
`subsection-aggregates.json`. Failed setup attempts and exact tool hashes remain
with the profile. No benchmark results, SDK or source inputs were replaced.


## December30 clean website generation and compilation

Successful local run: **158.68s (2m39s)** for 372 routes, with installed tools
and checked demo/dependency caches retained. Five generated website trees were
removed and the compiler project/output directory was new. This is a clean
website-output build, not an empty-machine/toolchain-install benchmark; no
quiet-machine or OS-cache-flush claim.

| Phase | Seconds |
| --- | ---: |
| Preparation and site generation |75.61|
| Export to ordinary Gandr compiler inputs |1.24|
| Full GSX/Wasm/native website compilation |81.76|
| Total |158.68|

Preparation includes required demo/extension bookkeeping and SDK/Learn packages.
The successful run reused checked SDK/example compilation results; Learn
packaging/validation still took 26.14s. An earlier attempt with a changed SDK
spent 218.85s in Learn preparation before source export failed. Keep those
scopes separate rather than describing all preparation as page generation or
adding failed attempts to the successful clean total.

The clean pass exposed and fixed relocated streaming-host HTTP-policy imports,
three missing API links, and a cold-read stat comparison that treated atime as
a concurrent content change. The dependency fence now uses device/inode/size
and nanosecond mtime/ctime, retaining actual mutation/replacement detection.
Its focused doit fixture passes cold reads and concurrent-write rejection.
The previous watcher exited when generated input directories disappeared; the
retained native site was restored during repair. Future clean runs should pause
the generator before removing its inputs, while retaining a standalone native
listener until promotion.

Evidence: build/site-clean-20261231T021308Z-retry3/timing.json, preparation-timing.json,
compiler.log, retained clean-native and candidate-smoke.json. Earlier failed
attempts remain in the adjacent original/retry1/retry2 directories. The candidate
served landing, Reference/effect and Features successfully on 5590 and that
staging listener was stopped. B366 Brotli work was staged privately and its
compilation/tests ran only after the timed build finished. The subsequent
normal dev watcher includes that validated Brotli increment on 5575; its startup
and checks are separate from the clean timing.

## December30 prerequisite and Learn follow-up

The prerequisite coordinator now shares already-read file digests across stages
of one process, including their initial persistent-cache snapshots. Its closing
source/tool checks and the cache's closing input snapshot still read bytes
afresh; directory membership, executable bits and output validation remain.
It also avoids reading all outputs for an invocation that has no matching
session entry. A focused warm coordinator check over the real249 source files
and installed tools, with an isolated one-file output, fell from a median0.276s
to0.200s (three observations each, about27%). This is not a whole-site timing.
Evidence: build/website-efficiency/prerequisite-comparison.json. Existing cache
and33 real-process prerequisite observations pass, including mutation/corruption.
Three warm stage checks read about86MiB fewer bytes through the coordinator's
digest helper when retaining those fresh fingerprints between stages; generic
cache closing snapshots still read independently. The recorded timing for that
small follow-up is an uncontrolled observation, not a full-site comparison:
build/website-efficiency/prerequisite-session-reuse.json.

Learn preparation consumes the curriculum it just extracted rather than
launching the extractor twice. Unchanged source-inventory/audit files retain
their timestamps. ZIPs are written once, after final lesson associations.
The installed-SDK cache can retain a source-backed compiler diagnostic as an
explicit failed/default-profile check: the package remains source-only and has
no runnable-app claim. SDK/project/recipe/environment changes invalidate it;
timeouts, missing tools, build/link and native-run failures are not cached this
way. A focused real-SDK fixture verifies reuse, source-only labeling, identical
archive bytes and rejection of corrupted or misclassified evidence.

SDK packaging follows actual packager/launcher recipe references for scripts
and tools instead of watching their entire contributor directories. Framework,
toolchain, guide, template and pinned-dependency inputs remain conservative.
The bounded archive fixture verifies that an unrelated website script no longer
repackages the SDK and that nested launcher inputs are discovered. No full
website rebuild or remote publication is part of this follow-up.

The complete161-project Learn regeneration measured26.36s before and4.33s after
with warm delivery checks (cProfile instrumentation on both, about84% less).
Every archive SHA and execution classification matched. The first pass after
changing the verification recipe took222.92s to refresh delivery evidence; that
cold cost is separate. The validated warm candidate was adopted locally without
changing downloadable archive bytes. Evidence:
build/website-efficiency/learn-regeneration-comparison.json and the three saved
profiles/logs. This does not replace the158.68s full clean-site baseline.

Verification policy now lives in scripts/learn_sdk_checks.py, separately from
ZIP/README assembly. Receipt keys include that helper, SDK/environment, exact
commands, expected native stdout and project files; temporary project paths
are normalized. Changes to the compiler entry/flags therefore invalidate proof,
while metadata-only packaging changes do not. The real-SDK fixture changes a
generated README, observes changed ZIP bytes, and makes zero SDK compiler calls.

The final separated policy measured4.85s for the warm161-project regeneration
(26.36s baseline, about82% less); all161 archives/classifications still match.
Its one-time cold receipt refresh took253.76s with focused tests overlapping,
so that value is not a controlled before/after comparison. The final validated
candidate is published locally. See
build/website-efficiency/learn-final-policy-comparison.json.

A single live prose edit on `/learn/why-gandr` reached the compiler input in
0.264s and was returned in HTTP HTML in1.861s. Restoring the original bytes took
0.269s and0.416s respectively, benefiting from the existing renderer cache.
No requests failed, and both authored/exported sources were restored. These are
two observations on the running site, excluding browser reload/paint, not a
new clean-build timing: build/website-efficiency/live-edit-observation.json.

The remaining blanket website catalog/host/generator entries were removed from
prerequisite common inputs. Existing recipe discovery follows their actual
Python imports and literal Bash launcher inputs instead. The documentation proof
now declares its own recipe closure too. The subprocess fixture checks that
unused catalog/host edits reuse a result, then adds a real catalog read and
verifies that edits invalidate it. Actual recipe inspection confirms the auth
builder retains its host/catalog inputs, the stream builder retains its catalog,
and the async-choice compiler check needs neither. Compiler/runtime/package and
pinned-dependency roots remain deliberately conservative. Evidence:
build/website-efficiency/prerequisite-recipe-coverage.json and
prerequisite-derived-input-tests.log. SDK toolchain inputs likewise omit the
website cache/coordinator implementation, which is not shipped by the packager.

The core-demo dependency query now requests all13 verification plans in one
native-tool invocation. Its single-profile output is unchanged; multiple plans
are canonical newline-delimited JSON, buffered until all requests succeed.
The caller validates count/order/profile/coverage before using source paths.
Focused single/batch equivalence and empty-output failure checks pass. The warm
query observation improved0.991s→0.209s with the same159 source paths:
build/website-efficiency/core-plan-query-comparison.json. Native Goose check and
format checks pass; no application or Wasm compilation was needed.
