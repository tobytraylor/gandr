# Website development through the normal Gandr watcher

The website producer writes an ordinary source project under
`build/website-source`. Compilation uses the same Goose-written CLI, route build
tool, page caches and server coordinator as an installed application.

```sh
make dev
# Reuse prepared executable demo dependencies:
make dev ARGS="--prepared --port 5575"
```

`website/dev.py` supervises two processes:

1. `website/generate.py --watch` observes authored content and prepared demo
   inputs. It extracts documentation/example source and writes changed bytes
   into the source project. It does not compile filesystem pages, run page
   renderers or start an HTTP server.
2. `gandr dev --watch build/website-source` observes that project and refreshes
   discovery/host inputs without compiling every page. Browser requests select
   route GSX/Wasm/native compilation. The existing development client polls for
   its current route automatically, so edits still rebuild/reload open pages.
   Unrequested changed pages wait. Browser reload and CSS replacement use the
   normal native development transport.

The source producer uses metadata to notice changes, with cached content hashes
and directory membership checks. Publication checks source bytes. Source batches
write `source-generation` as pending before changing compiler inputs, then write
its completed identity after the source plan. The native builder rejects a
pending or changed generation. Identical source files retain their bytes and
modification times; generated compiler outputs are excluded from producer
ownership. A generated input plan is an internal build artifact, not a second
user-authored configuration format. Project configuration remains Goose.

The website host can start before the home route is compiled. Shared Source
navigation loads component text lazily from the captured route snapshot and
refreshes it when the development revision changes. Missing capture metadata
produces a retryable Source response instead of aborting host startup; live
working-tree bytes are not substituted for captured source. The December31
landing update exercises cold startup, requested compilation and exact shared
Source bytes in `build/landing-source-assets-checks.json`.

Initial preparation checks the executable examples and builds specialized async
and other demo libraries. `website/build.py --prepare-only` stops before website
route compilation. `website/build.py` prepares these inputs, exports the source
project and calls the normal native build. `build/reactor` is then a shell
launcher that sets the project working directory and executes the actual binary
at `build/website-source/build/gandr/native`; it is not a second host build.
The website distribution packages that binary and its selected input/assets.

Ordinary Markdown, layout and page edits flow through the producer to the native
watcher. CSS replacement preserves existing DOM and reactive values. Page edits
use content-addressed native route libraries; an unrelated host remains running.
The coordinator retains the resident GSX compiler across builds.

December29 B338: first uncached visits show development loading feedback until
the requested SSR and matching client are ready. Repeated tab requests share a
build. A failed edit retains the current document with compiler diagnostics;
repair reloads automatically. Unrelated changes whose route outputs are equal
do not reset the open page. Source generation remains independent of page
compilation. Normal build/check/export still cover the selected full route set.
See [request-driven module details](native-route-modules.md#accepted-next-step--on-demand-development-compilation).

The actual372-page local site now uses this path on5575. A non-quiet one-line
edit/restore observation was5.54/5.57s, versus6.57/5.68s in the preceding cache
batch. These are local observations, not a precision benchmark or a claim of
subsecond iteration. The principal delivered change is avoiding compilation of
unrequested routes. Source generation, discovery and watcher validation remain
work to reduce under B335. Focused results, logs and compatible prior-native/
snapshot rollback are under `build/on-demand-dev/`; qualification is recorded in
`build/on-demand-dev/qualification.json`. No full-site sweep, fresh SDK packaging
or remote publication was performed.

December30: ordinary GSX route, mounted Markdown and website CSS edits reuse the
already-discovered source inventory. Directory timestamps are hints: when they
change, cached immediate entry names/types distinguish an atomic file replacement
from membership changes. Added/removed/renamed files and generated preview
membership changes rediscover inputs, as do structural/import/generator edits.
The same checked inventory is passed into export. The existing source-project
check covers content/atomic saves, generated additions, rename/removal and forced
structural discovery.

Watch exports also retain process-local verified source/copy identities and their
exported hashes. Reuse requires unchanged device/inode/size/mtime/ctime at both
paths, matching source/output roots and the previous published hash. Otherwise
export rereads, transforms, hashes and compares the bytes. Every candidate's
source/copy identity is rechecked before completing the generation; failed
exports do not advance the cache. Deletions retire both the copy and cache entry.
CSS-only changes preserve the compiler generation. The cache resets on producer
restart; ordinary non-watch exports still validate every ordinary source file.

An instrumented unchanged372-route export observed1172ms full validation versus
551ms warm watch export, with3346 files reused. Parent-process `read_bytes` calls
fell from6698/76,127,281 bytes to6/621,198 bytes. This excludes helper-process I/O,
inventory discovery, content preparation, compiler and browser time; the machine
was not confirmed quiet. Evidence:
`build/native-build-optimization/incremental-export-observation.json`.
The existing source-project check passes warm reuse, edits/additions/deletions,
copy repair, CSS-only generation and concurrent-source-mutation rejection.
The updated producer is active on5575. One actual CSS edit/restore reached the
exported project in605/653ms, reusing3345 files with no compiler-generation
change; original source bytes were restored. This excludes browser visibility.
Evidence: `build/native-build-optimization/incremental-export-live.json`.
Validated immutable SDK downloads use the bounded
reuse described below. Watch carries matching identities from the checksum-verified
current publication instead of rehashing every unchanged native library. New or
changed candidates retain checksum/ABI validation, and the serving dispatcher
still hashes each library before loading it. Normal builds retain full validation.
A changed publication during a build is rejected. The focused two-route proof is
`tests/published_native_cache.py`; measured edit traces are under
`build/website-edit-loop`.

The public source project excludes proposal/design Markdown and private generated
backlog artifacts. Only canonical status is separately watched; concise overview
links open GitHub. Editing unrelated private design prose does not regenerate the
website. Detailed roadmap pages are not compiled.

Documentation extraction is a doit0.37.0 task declared in
`website/buildtools/generation_tasks.py`. Its dependencies are `docs/examples.json`,
the registered files/inline/snippet sources and the extraction entry/driver files.
Existing `file_dep`, `targets` and `config_changed` APIs track freshness; this
replaces the broad “any documentation edit” extraction trigger. Initial watch
checks the task too. Missing snippet/preview targets regenerate; registry changes
also retire obsolete generated previews. Input identities captured before the
action reject concurrent edits and restored-mtime changes before export. This
guard supplements doit's dependency state; it is not another scheduler/database.
The task database is private under `build/website-source-plan/documentation`.
Compiler/runtime edits still require explicit prerequisite preparation.

Run `make setup-website` once, then `make dev`; the isolated environment installs
only the hash-pinned MIT-licensed wheel, without source builds/hooks or bytecode
compilation. Installed applications and ordinary source export need no doit.
The actual37-source/44-case documentation registry observed258ms unconditional
extraction,286ms cold doit registration and4ms warm skip. This is non-quiet stage
timing, not whole-site/browser latency. The generated snippet bytes/mtime match.
Evidence: `build/native-build-optimization/doit-documentation-observation.json`.
One focused real-extractor test covers warm/unregistered skips, restored-mtime
atomic saves, missing previews, registry removal and concurrent-edit recovery:
`.tools/website-python/bin/python tests/website_generation_tasks.py`.
The local5575 watcher uses this environment. One unregistered Markdown edit/
restore skipped extraction, preserved snippet bytes/mtime and reached exported
source in905/957ms, excluding compiler/browser time. Authored bytes were restored.
Evidence: `build/native-build-optimization/doit-live.json`.

The subsequent pass uses the same doit adapter for example display generation,
feature/roadmap data and the Source navbar. Example dependencies come from the
existing catalog/module manifests: primary/multi-file sources, wrappers, Counter,
generator packages and the documentation output receipt's actual run artifacts.
The watch command remains `gsexamples --bootstrap`; strict per-example receipt
validation is still a separate publication operation. No test plans execute just
to refresh a source display. Feature comparisons and fragment outputs come from
the existing capability manifest. Output identities recorded through doit's
`value_savers` detect missing or replaced targets; changed candidates run their
original generators and input fences.

Watch-only export tasks also reuse the existing compiler-bootstrap receipt for
include-planner source/tool/directory dependencies, sitemap generation and the
include planner's existing per-route cache. Sitemap input is a stable projection
of canonical route URLs, so prose/title edits do not dirty it. Include selection
tracks route/layout/shared/optional/module inputs and the planner's recorded
transitive sources. Its checksum-verified planner/cache implementation runs when
those inputs change; CSS-only updates can skip it. Compiler environment/config
and source-directory membership changes invalidate helper reuse. Normal exports
still invoke the original complete bootstrap and include-cache checks.

An unchanged372-route comparison, with validated exported-file reuse on both
paths, observed204ms for expanded watch preparation/export versus482ms for the
prior documentation-only doit path. All seven tasks skipped on the warm pass;
496 generator outputs were also hash-compared unchanged in the initial actual
generator run. These are non-quiet observations excluding inventory discovery,
route compilation and browser visibility. Evidence:
`build/native-build-optimization/doit-expanded-observation.json` and
`doit-preparation-observation.json`. An earlier comparison where the baseline
rewrote include-cache output correctly forced revalidation; that observation is
retained as `doit-expanded-baseline-overlap.json` rather than used as warm timing.
Focused tests are `tests/website_generation_tasks.py`,
`tests/website_generation_preparation.py` and `tests/website_source_project.py`
under the pinned website interpreter; no full suite or SDK/site packaging ran.

Live5575 checks passed non-example CSS edit/restore at279/378ms to exported
source, with all planning helpers skipped, and unregistered Markdown at933/982ms
with include selection correctly rerun. These exclude compiler/browser time;
original bytes and snippet output were restored. Evidence:
`build/native-build-optimization/doit-expanded-live.json`.
The first CSS probe exposed a genuine dependency: the async-animation catalog
project includes the entire `website/site.css` alongside its dedicated stylesheet.
Changing that global CSS therefore regenerates its displayed source/source-map
and invalidates include selection. The old prefix trigger missed this source-view
refresh. The corrected graph preserves fidelity; evaluating removal of that
unnecessary broad teaching input is a separate cleanup candidate. The initial
harness expectation/final restoration are recorded in
`doit-expanded-live-attempt1.json`. Changed-page include planning remains the
principal measured producer-side work after this pass.

The closeout removes `site.css` from the illustration's displayed project files;
its own `visualizations/async-execution.css`, GSX/player and clock script remain.
Runtime stylesheet loading is unchanged. Global CSS now changes only its exported
stylesheet, without regenerating the example/source-map or include selection.

Changed-page include-cache path validation now uses standard `functools.cache`
within one invocation and normalizes the root once. Final publication bypasses
that path cache and freshly resolves the original spellings, then verifies
content/provenance as before. A focused retargeted-symlink case rejects the plan
and preserves both prior output and cache. Catalog modules are read/hashed once
before reconstructing their aggregate checksum, instead of reading twice.
The real372-route private probe selects identical includes:1 built,371 reused.
Instrumented Python profiles observe1.141→0.804s and7852→1311 path resolutions;
these include profiler overhead and are not browser-visible latency claims.

Live global CSS edit/restore reaches exported inputs in279/380ms with no compiler
generation change or planning work. Markdown remains986/887ms in the non-quiet
observation, correctly replanning its changed route. Native planner startup/work
and later compiler/browser phases remain costs; this pass does not claim to
finish B335. Sources were restored and5575 is updated. Evidence:
`build/native-build-optimization/include-profile/{qualification,live}.json`,
`cache-proof.log`, and before/after profiles in that directory. Normal checksum
validation and runtime CSS behavior are retained; no full-site/browser/SDK suite,
Git publication or remote deployment was added.

Changed registered documentation fences are re-extracted as source; development
does not fabricate documentation verification receipts. Strict website builds still run
the documentation compiler/run proofs before publication. Specialized demo,
extension and runtime source changes require explicit prerequisite preparation;
the producer reports this rather than publishing stale compiled demos. Such
preparation is contributor work, not a Python requirement for installed apps.

Focused evidence: `tests/website_source_project.py` checks exact exported bytes,
no compilation, stable timestamps, untouched compiler outputs and completed
source generations. `tests/website_watch.mjs` edits only the private source tree
and passes Chromium/Firefox CSS/state, Markdown reload, Source fidelity,
last-good failure, repaired-route and removed-route checks. Reports are under
`build/native-build-optimization`. Full regression and precision benchmarks were
not run for this increment.

Awesome Goose and Goose Index were consulted during the build-process review;
reuse the existing native coordinator/cache primitives. Community watcher and
process migrations remain deferred under B301/B302.

## Direct Gandr-input edit path — December29

The latest B335 measurement excludes the website generator: its producer was
paused while one already-exported `/community` GSX page was edited and restored
in the372-route project. Save-to-visible time fell from5.80/4.87s to2.09/1.55s
(edit/restore). These are non-quiet diagnostic observations, not a precision
benchmark. The private input was restored byte-for-byte and normal producer/
compiler operation resumed on5575 afterward.

The native watcher now hashes each distinct file once per observation using the
Goose SDK dictionary, with full pathname comparison on hash collisions. It
clears that memo before every observation; it is not a stat-only or cross-scan
content cache. Private compiler request-queue events wake demand processing
without falsely marking authored sources dirty. Overflow/loss and the existing
periodic safety scan retain conservative recovery.

An edit affecting only existing page source files from the current route plan
invalidates demand immediately without repeating whole-site host preparation.
Configuration, shared/layout/native files, new/deleted routes and unknown input
changes retain complete preparation. Requested page builds still perform their
normal exact source/tool/package/batch and publication checks. The coordinator
does not accept a new authored fingerprint merely because a request finished;
a late edit must remain visible to the next observation.

The final fresh requested job took1.25s, including0.50s native module work and
0.47s combined initial/final tool fingerprint validation; cache-backed restore
took0.75s. Browser polling/reload and source observation add to these times.
Evidence and per-stage traces: `build/gandr-input-loop/qualification.json`.
Focused on-demand tests cover page edits, errors/repair, edits during builds,
route additions/removals and the normal full-build control. Notification checks
cover rename, directory loss and polling recovery. No full suite or SDK packaging
was added for this optimization.

### Direct compiler-input continuation

Native CLI/site-build content hashing now uses the pinned Goose hash package
through `packages/cli/build_hash`, with CPU dispatch and a portable Goose
fallback. It preserves existing hash identities and full initial/final content
validation. There is no cross-build timestamp-only tool authority. Browser and
generated application hashing stay unchanged.

Route emission reuses its existing validated-content table before rereading
shared dependencies for stale unopened manifests. Every expected dependency
identity is compared, demanded mismatches fail, and final validation rereads
each distinct observed file. The focused shared-edit proof checks both the
unopened stale manifest and the actual snapshot source bytes.

With the generator paused, the372-route direct page edit/restore is now
1.31/0.84s, versus2.09/1.55s before this continuation. Requested helper work is
0.66/0.15s, with about0.51s spent on native compilation in the fresh case;
tool hashing is0.068s and route emission0.047s. These are non-quiet diagnostic
observations for one text-only page, not precision or general performance
claims. Normal producer/watcher operation resumed after byte-exact restoration.
Evidence: `build/gandr-input-hash/qualification.json`. Focused checks:
`npm test -- --build-hash-only` and `npm test -- --on-demand-dev-only`.

### Native compilation continuation

Eligible development pages now link their changed C against a cached, checked
PIC runtime object emitted by the pinned Goose compiler. Hidden runtime symbols
keep each page library's live state private. Package/custom-toolchain cases keep
the full Goose driver. This does not change production compilation or browser
state sharing. The first runtime object costs about462ms once; its receipt and
each page link verify its bytes, and corruption triggers regeneration.

The warm native stage is118ms versus507ms, and the whole selected helper is277ms
versus658ms. The372-route text edit is visible in1.02s versus1.31s, with cached
restore0.83s. Source generation is excluded; these are non-quiet local diagnostic
measurements. The focused proof also covers hidden exports, object reuse/repair
and package fallback. See [native runtime contract](native-route-modules.md#cached-private-runtime-object--december29)
and `build/gandr-native-profile/qualification.json`. Native cold-cache cost,
package eligibility and browser polling remain distinct from warm build work.

### Coordinator settling and dispatch continuation

The filesystem-site coordinator now honors the remaining25ms source quiet
deadline, rather than adding a100ms wait, and checks child completion before
waiting at10ms intervals during a build (previously50ms). Idle notification
handling and periodic2s source safety checks are unchanged. Pending edits defer
queued demand until source observation completes; old-generation requests are
discarded before dispatch, including between jobs in a queued batch.

Request-directory observations show queue-to-dispatch already about4–9ms with
10ms status sampling. Source readiness improves171/192→100/100ms, and observed
request wrapper/completion overhead66–68→25–35ms. Fresh save-to-visible stays
near1.05s while cached restore measures0.60s in the paired local run. The250ms
browser polling/reload phase is unchanged and masks part of the gain; native
work also varied on the non-quiet machine. These are diagnostic observations,
with source generation excluded. The existing demand proof adds stale queued
requests during settling; it passes with prior lifecycle/cache/error controls.
See `build/gandr-dispatch/qualification.json`. Browser handoff is the next
proposed optimization, not part of this coordinator change.

## Shared dependency and immutable asset reuse — December29

The native site-build helper memoizes repeated shared/source dependency hashes
and package-tree fingerprints within one build. Before publication it freshly
verifies each recorded dependency and package membership; route, tool, output
and generation validation remain in place. The memo is cleared for the next
build. This is source-validation reuse, not a general stat-only artifact cache.

The existing Goose include planner now accepts optional source definitions and
selects them by actual component references. Generated documentation snippets
are included by 18 of the current 372 pages instead of unconditionally by all
397 former pages. Required shared components remain shared. Include selection
and changed selected-file content remain part of cache identity.

Source export separately records validated, manifest-listed SDK downloads in a
private receipt. Matching source/destination device, inode, size, nanosecond
mtime/ctime and expected manifest hash allow reuse without full-payload reads.
Changed or missing identities require exact hash validation/copy/repair; source
mutation checks and pending-generation fencing remain. Files stay independent,
without hardlinks. This is a local trusted-build optimization; deleting the
receipt forces validation. It does not replace distribution checksum checks.

Focused tests: `tests/site_dependency_cache.py` invokes the actual production
helpers and rejects changed files/package membership; the former optional-include
cache checks are superseded by `tests/website_example_includes.py`; `tests/website_immutable_assets.py` checks
receipt reuse, corruption, mutation and path guards. The combined export had
22,059,606 eligible SDK bytes and no full-payload rereads on its unchanged pass.
One actual GSX edit/restore appeared in Chromium in 6.57/5.68 seconds, versus
8.97/7.68 before this batch. These are non-quiet local observations, not a
precision benchmark or clean-build timing. Evidence:
`build/website-opt-batch/qualification.json`. B335 remains partial.

## Declared includes replace native discovery — December30

The website now feeds declared dependencies directly into its Python/doit tasks.
`tools/examples.goose` emits each page's component and each generated symbol's
required module files. `website/buildtools/page_dependencies.py` lists handwritten
page/layout providers and reads the existing Markdown example directives outside
code fences. The general compiler still parses GSX imports and checks types;
Python does not analyze GSX source. The separate native include planner, its
bootstrap and per-route discovery cache, and their two obsolete cache tests are
removed. Earlier planner/cache measurements above are historical.

Both source export and the direct site builder consume the same declarations.
Doit tracks their input files and skips unchanged selection; normal exports
validate the declarations afresh. Module hashes, aggregate reconstruction,
path containment and fresh input checks remain. Declaring another handwritten
GSX provider means updating this small website configuration, rather than
building a second language dependency analyzer.

Selection exactly matches the former planner on all372 current routes; generated
GSX/module hashes are unchanged. One local declared-selection observation was
about144ms, excluding source export, compilation and browser handoff. Focused
partition/Markdown and source-project checks pass; this is not a clean-site
benchmark or full-suite claim. Evidence: `build/declared-page-dependencies/`.
A real5575 Markdown edit/restore reached exported compiler inputs in429/528ms;
only include selection reran, source bytes were restored, and `/health` returned
200. This excludes compilation/browser reload and is a non-quiet observation.
See `build/declared-page-dependencies/live.json`. B335 remains partial for the
remaining compiler/browser iteration work.

## Historical B331 implementation and evidence

The following describes the earlier website-only capsule implementation, which
has been superseded by the shared workflow above. Its saved measurements remain
historical evidence, not the current native watch contract.

### Earlier incremental website development watch

B331 is contributor tooling for this documentation application. Application
semantics and rendering remain in Goose/GSX; Python coordinates processes.
Installed Gandr applications do not acquire a Python or Node requirement.

## Use

From the repository root, after the contributor setup:

```sh
make dev
# Or keep a separate preview on the reserved staging port:
make dev ARGS="--port 5590 --jobs 4"
```

Stop any existing listener on the chosen port first. The initial full website
preparation runs once per watch session, synchronizes checked source-linked
documentation, prepares executable examples and builds the native host. This is
a bootstrap preview, without fresh example publication-receipt claims. Normal
release/build verification remains separate. Outputs and logs are under
`build/website-dev`; Ctrl-C stops the watcher and its owned server.

## Coordinated stages

A single coordinator watches authored inputs, debounces writes and excludes
its generated output directories. Changed content hashes select work. This is
not two independent watchers racing over partially generated input files.

1. The website generator discovers routes and Markdown/layout inputs. Ordinary
   content edits reuse prepared examples, catalogs, bindings and SDK downloads.
2. Existing compiler dependency/output hashes select affected pages. Independent
   page compiler jobs can execute concurrently, bounded by `--jobs` (default up
   to four). Each invokes the actual Goose-written compiler as a command; no
   resident compiler daemon is required.
3. A small native Goose renderer produces each changed page's HTML, head and
   initial state from its compiled model. Interactive pages retain their matching
   compiler-generated Wasm. Captured Source bytes are checked against the route's
   dependency hashes.
4. Immutable content-addressed page capsules and Wasm files are written before
   one atomic current-generation update. The existing native host reads this
   opt-in development snapshot, so ordinary page edits do not relink it.
5. A development-only browser transport reloads changed content. CSS-only changes
   replace stylesheet links without reinitializing Wasm or discarding page state.

The server keeps serving the last good generation during builds. Failures show
build diagnostics in the watcher log and keep that generation. Fix and save to
retry. Multiple generated targets may need rebuilding for one shared input;
"incremental" does not mean ignoring dependent files. New and deleted routes
use the same discovery path, with explicit removed-route entries preventing the
old embedded page from reappearing.

## Fast path and broader preparation

- CSS-only edits: no compiler or native link.
- Route, shared component, layout and Markdown prose edits: discover dependencies,
  compile affected pages, render those pages and publish one generation.
- Changed Markdown code fences/preview annotations, executable examples, compiler,
  runtime, extension or generator source: rerun complete preparation and restart
  the native host after success.

Code-fence changes must not bypass example checking by being treated as prose.
Per-page Source views use the same captured dependency closure as the current
dev page. Standalone shell/shared Source endpoints remain the host's prepared
snapshot until a broader preparation; they are not live filesystem browsers.
A non-CSS page edit reloads the browser and resets state; general state-preserving
component/Wasm replacement remains separate B120 work.

The development reader is enabled only by the host's `GANDR_WEBSITE_DEV`
absolute directory setting. Production builds embed their usual route outputs
and omit the development script. This is not a deployment adapter or production
request-time compilation. Development preparations still scan the route inventory;
there is room to reduce that overhead without changing correctness.

## Reuse and qualification

[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were consulted for
existing capabilities. Reuse the
current compiler page cache, include planner and native renderer. Keep community
filesystem-watcher adoption deferred under B301 rather than changing dependencies
as part of this website-specific increment.

Focused evidence is under `build/website-watch`. The first isolated prepared-copy
check rebuilt `/reference/signal` in about 7.2 seconds while reusing 258 other
pages, with no native-host relink. These are observed development-cycle times,
not precision runtime benchmarks. Chromium and Firefox checks cover CSS state/DOM
retention, one-page reload with matching Wasm, updated Source bytes, failure
retention and recovery with the same native process. The finished harness passed 12
observations including new-route publication and deleted-page/Source 404s.
Route inventory changes invalidated dependent documentation catalogs (about
12 seconds in this check), rather than pretending only the new page depended
on discovery.

The browser harness deliberately edits only an isolated prepared copy below
`build/`, refuses the source checkout and restores its inputs. With its watcher
already running on a reserved port:

```sh
GANDR_WATCH_ROOT="$PWD/build/prepush-review/source-snapshot" \
GANDR_WATCH_LOG="$PWD/build/website-watch/watcher.log" \
GANDR_SITE_ORIGIN=http://127.0.0.1:5590 node tests/website_watch.mjs
```

`--prepared` is an explicit local qualification shortcut for an existing successful
website build. The ordinary `make dev` entry always performs initial preparation;
do not use the shortcut to claim a clean build or production publication.

## Follow-up optimization candidates (B045)

One warm single-Markdown edit was profiled separately after B331: total6.45s,
website include planner3.16s, route/Source emission1.71s, remaining scanning/cache/
publication1.33s, and compilation commands0.247s. Exact subprocess observations
are in build/website-watch/timing; warm command times are not clean compilation
benchmarks. The user subsequently authorized items1 and2 below with two isolated agents.
Item3 remains proposed; it is not part of this implementation batch.

1. Cache include-plan results by route and their complete shared/layout/example
   dependency closure. The current planner reloads the generated aggregate and
   scans every route/layout each invocation. Reuse unchanged per-route results,
   parse repeated shared/layout inputs once, and recompute the affected closures.
   Preserve parser-based references and source hashes; do not infer dependencies
   from rendered HTML or stale prose/fence assumptions.
2. Avoid full native dispatcher/embedded Source-module generation during fast
   website development. The current final `gsroutes --emit` builds the complete
   production module although the dev host publishes separate page capsules.
   Separate manifest/provenance collection from native-module serialization,
   retaining validated dependency hashes and refreshed current page Source.
   Normal full builds retain the production dispatcher and complete validation.
3. Reuse hashes of shared inputs/toolchain within the running coordinator and
   avoid repeated page-cache checks across unrelated routes when the input graph
   is stable. Missing/changed outputs, source edits during builds and new/deleted
   routes must still invalidate correctly. Measure after the first two items.

The first two stages account for~4.87s of the observed6.45s; that is opportunity,
not a promised saving. Adapt the existing stage-cache/dependency infrastructure
(`scripts/gandr_build_cache.py`) rather than introducing another cache system.
Awesome Goose and Goose Index were consulted again; this work targets Gandr's
existing parser/provenance pipeline, so no new community dependency was selected.
Community watcher/process replacement remains separately deferred B301/B302.

## Implemented planning and metadata follow-up

The first two B045 candidates above are implemented. The website helper keeps
parser-derived per-route include selections with content-checked inputs and
integrity-checked cached entries. One cold batch computes all misses; ordinary
prose edits replan only their route. Shared/imported helper and catalog changes
invalidate conservatively. The native Goose planner now records actual parsed
module hashes before resetting its temporary route state. Generated aggregate
bytes, module hashes and reconstruction remain checked on cache hits.

Fast site builds call `gsroutes --manifest-only`. It validates compiled manifests
and emits the same title/interactive/layout/stylesheet/Source metadata without
rewriting `routes.goose`. Production `--emit` retains the dispatcher. Distinct
imported source bytes/hashes are reused within a generator invocation, with a
final consistency check, and Source hashes are calculated once per snapshot.

Observed single-page edit:6.24s before,3.07s and2.99s warm afterward (~51% less).
A first cache fill took5.45s. Both warm runs rebuilt one page/reused258 and kept
the production dispatcher bytes unchanged; actual SSR text and captured Source
were checked. These are development-cycle observations, not runtime benchmarks.
Evidence: build/website-watch-optimizations/timing/comparison.json.

Focused native tests cover two actual Markdown routes, a changed shared imported
GSX helper, fresh-versus-cached selection, entry corruption, route add/delete and
aggregate rejection. Browser checks retain CSS state, matching Wasm and Source,
compiler failure retention and re-adding an already compiled/deleted route. The
latter exposed a watcher admission bug: a valid reused artifact still needs a
new dev capsule when the route returns; that is now handled explicitly.

The third candidate, reducing repeated hash/cache checks, is now implemented
(see the following section). Its original constraints remain: do not skip
hash validation or rely on timestamps alone: start with reusing a digest for the
same stable input within a build, keeping a fresh publication consistency check.
SDK/Goose/tool flags may be fingerprinted once per watch session, with explicit
invalidation for tool replacement. Targeted invalidation still needs new/deleted
routes and changed shared dependencies.

Regular installed projects invoke `gandr build .` or `gandr dev .`; the native
Goose CLI selects the filesystem-site helper from executable `build.goose`.
That helper discovers routes, invokes GSX compilation for each page/layout chain,
builds per-page interactive Wasm and links the native application. The current
consumer helper still visits GSX compilation per route; it caches matching Wasm
and native output. This website-specific selective GSX/watch cache is not yet
fully shared with that consumer path. Reconcile those implementations as B045
follow-up rather than claiming these contributor timings for installed apps.

## Implemented repeated hashing follow-up

Per-build `FileDigests` coalesces stable-file reads across concurrent page jobs,
checks inode/size/mtime/ctime identity before reuse, and checks identity again
after reading. Final publication re-reads each distinct protected source's bytes;
metadata is a cache hint, not the final proof. The helper include cache uses the
same implementation. Fast website builds no longer create the unused global
prerequisite BuildSession. Normal production preparation remains unchanged.

The watcher retains the actual Wasm SDK content fingerprint in memory. Unchanged
SDK identity reuses that planning fingerprint; selected SDK changes are watched
and invalidate preparation. Builds verify SDK membership/identity around their
work and recompute its content fingerprint before publication. Failed builds
invalidate the watcher's hint. No cross-session/on-disk fingerprint cache or
new dependency was added; Goose library directories were rechecked and the
existing Python/hashlib contributor boundary retained.

The same one-page case improved3.17s→2.60–2.62s (~17–18% less), built1/reused258,
with captured rendered text/Source and unchanged dispatcher verified. Page-cache
phase0.79s→0.45s. One measured build had5736 hash calls,3676 cache hits and2060
content reads, including fresh validation. Browser session recorded SDK reuse.
Focused10 hash/tool,9 native dependency-cache,23 route and12 browser checks pass.
Evidence: build/website-hashing/summary.json. These are contributor build times,
not framework runtime scores or evidence of installed consumer watch parity.

## Normal application watch follow-up

B332 now supplies the separate native `gandr dev --watch PROJECT` command,
including per-route GSX reuse for supported filesystem-site applications. The
website coordinator remains contributor-side Python; installed app watching
and builds are Goose-owned and do not need Python or Node. See
[native-project-watch.md](native-project-watch.md) for its current boundaries.
Earlier consumer-gap observations above are the state before that increment.

## Dirty-file traversal — December30

Website watch now starts each batch with changed paths and selects existing doit
nodes from their declared input/output edges. Successful nodes compare output
bytes and propagate only changed outputs; unrelated task declarations do not run.
Doit still owns task execution and persisted success state. The watcher also
observes task-only inputs and generated targets, separately from exported source.

Route discovery depends on file membership and the route tool, rather than page
body contents. Include selection depends on an explicit Markdown-reference
projection plus catalog declarations, rather than prose. The current route plan,
reference lists and selections stay in the running producer. Existing metadata
changes update their nodes; structural additions/removals refresh declarations.
No GSX parser or alternative generic build scheduler was introduced in Python.

Export receives the resulting changed-file set. Unchanged verified records are
carried forward; only dirty/new copies are read and validated in that batch.
Output byte equality stops compiler-generation changes. Startup and normal
non-watch exports retain full validation, and periodic watch safety checks find
missing/replaced copies for targeted repair. Files edited during preparation are
retried; touched exports retain pre/post mutation fences and last-good behavior.
Prepared demo/library source changes still require the existing explicit
prerequisite preparation; this does not automatically rebuild every capability.

The two existing focused checks cover output-equality traversal, independent
nodes, changed-value propagation, missing-output repair, one-file export,
prose/reference separation, and structural deletion:
`tests/website_generation_preparation.py` and `tests/website_source_project.py`.
Evidence: `build/dirty-website-graph/`. B335 remains partial; native compilation
and browser reload costs are separate from source generation.

The refreshed5575 watcher passed real prose edit/restore at155/284ms to generated
compiler inputs. Each batch processed one exported file; route discovery,
include selection and all four content generators stayed untouched. Changing an
explicit example reference reran include selection at562/437ms (edit/restore),
while still processing only that page copy. Original bytes were restored and
health returned200. These are non-quiet source-generation observations, excluding
compiler/browser latency; see `build/dirty-website-graph/{qualification,live}.json`.

## Per-example display nodes and graph wiring review — December30

The Goose example generator records its actual file reads and emits247 nodes:
245 displays, navigation and shared assembly. Python consumes this generated
`build/site-examples/tasks.json`; it does not maintain the source lists or one
handwritten task per example. The native bootstrap receipt supplies imported
compiler/generator/SDK dependencies, replacing the duplicate Python package list.
The trusted watch path sends the dirty component names to one generator process.
Unchanged modules are reused with recorded hashes; selected modules and metadata
are regenerated. Ordinary full/verified generation remains complete. Internal
node fragments are build products, excluded from the source export.

A real source edit changed only `ExampleRouteLayouts.gsx`; all other display
module bytes and mtimes stayed unchanged. Missing-module repair selected that
same node, one invocation handled each dirty subset, and restoration reproduced
all prior module hashes. Shared navigation stayed untouched. Existing source/
include checks retain exact aggregate reconstruction. Evidence:
`build/example-display-nodes/nodes-proof.json` and `nodes-proof.log`.

Remaining explicit wiring was reviewed:

| Wiring | Decision and reason |
| --- | --- |
| Preview route to example source | Removed the19-entry duplicate table. Derive it from catalog preview/source declarations, omitting existing page/layout files. All372 route include lists match. |
| Per-example source/project/file edges | Generated from actual reads, including project file declarations and wrapper checks. No separately maintained Python list. |
| Generator/import/toolchain inputs | Read the native bootstrap receipt. Its original launcher still names the native entrypoints/package roots because that is the existing tool-bootstrap contract. |
| Task actions | Keep explicit command bindings: which executable/action produces a node is application behavior, not a file relationship that can be inferred safely. |
| Custom root pages, documentation layout and two composite players | Temporarily retain the small provider declarations in `page_dependencies.py`: these GSX references lack usable cross-directory imports or compiler-emitted reference metadata at this producer stage. Remove these when normal compiler metadata supplies the relationship; do not add another website parser. |
| Benchmark/feature generators and mounted documentation roots | Keep the explicit generator output bindings and URL mount choices. They specify what the website publishes rather than duplicating discovered source dependencies. |
| Shared source index/aggregate | Keep one assembly node because the current compiler/source-view APIs consume these single files. It still assembles all pieces; it does not rerender unrelated example displays. Further partitioning requires a consumer/API change, not just another graph configuration. |

B335 remains partial. Source generation, requested compiler output and browser
reload timing are reported separately; no full-site build, release packaging or
remote publication is part of this increment.

### Actual remaining handwritten dependency edges

The earlier wiring table mixed actions/publication choices with graph edges.
The remaining *source-derivable connections* are specifically:

- Custom GSX pages to generated providers (`PAGE_SYMBOLS`/`PAGE_FILES`), including
  `/samples` and the legacy Todo page to `ExampleTodo`, the landing page to
  snippets, and the example index to navigation.
- Documentation layout to generated navigation (`LAYOUT_FILES`).
- Two composite player definitions to their source display components
  (`SYMBOL_REQUIRES`).
- Benchmark/feature/roadmap pages and the async-dispatch lesson to their provider
  files in `extra()`.
- Some navbar/capability task input paths in Python, which could be emitted by
  those generators or read from their normal compiler dependency manifests.
- Producer stage order, currently wired in Python rather than wholly computed
  from declared producer/consumer edges.

These are not inherent requirements to maintain a separate dependency list.
They remain until ordinary compiler/generator metadata exposes the corresponding
references/read sets. Do not replace them with another website-only parser.
Per-example reads and preview/source relationships are now derived; this does
not claim that every website edge is derived.

### Stage-separated local timings

The real5575 watch check measured:

| Change | Save to compiler inputs | Inputs to requested output ready | Requested route build itself | Save to ready |
| --- | ---: | ---: | ---: | ---: |
| Markdown prose edit | 0.165s | 1.030s | 0.476s | 1.195s |
| Example display edit | 2.493s | 24.141s | 0.499s | 26.634s |
| Markdown restoration | 0.163s | 0.677s | 0.184s | 0.840s |
| Example restoration | 1.507s | 21.590s | 0.207s | 23.097s |

The example batch regenerated only `ExampleRouteLayouts`, in one invocation,
with navigation and unrelated displays unchanged. Its shared generated Source
index also changed, which triggers native host preparation/rebuilding:22.277s
on edit and20.082s on restore. The requested route itself is fast; the total
example iteration is still slow because of this host coupling. Do not report
0.5s as its end-to-end build time. Both authored inputs and all prior generated
display/source-index hashes were restored; health returned `ok`. These are warm,
non-isolated local diagnostic observations with20ms HTTP demand polling; browser
polling/reload time is excluded. Exact stage logs and raw observations:
`build/example-display-nodes/{stage-timings,qualification}.json`.

Next proposed B335 increment: decouple mutable Source-view data from the native
host executable, retaining source fidelity and checked publication, so an example
text edit does not require rebuilding the server. Profile repeated declaration
materialization separately; no remaining speedup is assumed from this split.

## Source snapshots are runtime data — December30

The generated Source index no longer embeds example text in Goose code. Its
stable reader is authored in `website/host/source_index/example_sources.goose`
and copied unchanged to the existing generated package path. The generator
writes captured bytes, aliases, file identities and redirects to `sources.json`,
then publishes its SHA-256 in `revision.txt`. Both files are part of the checked
source export and native bundle inventory. The legacy bundle path explicitly
includes them too. This is server-side data loading, not SSG.

The reader uses the existing Goose JSON/SHA implementation and owned buffers
with offset/length handles. It validates a bounded candidate (format1,16MiB),
rechecks the revision and switches only after successful loading. It pins an
accepted snapshot at request entry; incomplete generations, bad checksums and
invalid data retain the previous valid snapshot. No raw paths from requests
select filesystem files. Cold invalid snapshots are rejected. Captured Source
remains independent of subsequent edits to authored files until regenerated.

The focused reader test verifies247 captured entries/620 project files, escaped/
Unicode bytes, aliases/file indexes, relocated loading, request pinning, valid
reload, corrupt/malformed rejection and checked bundle inclusion. Live Source
and Learn pages reflect an example edit and restoration; the host executable's
inode, mtime and SHA-256 stay unchanged. The earlier20–22s host rebuild is removed
for this measured path.

| Change | Save to compiler inputs | Inputs to output ready | Requested route build | Total |
| --- | ---: | ---: | ---: | ---: |
| Prose edit | 0.174s | 0.662s | 0.193s | 0.836s |
| Example edit | 1.374s | 0.677s | 0.203s | 2.051s |
| Example restoration | 1.366s | 0.675s | 0.203s | 2.041s |

Host preparation is now about0.21s with a reused executable, versus22.28/20.08s
previously. These are warm, non-isolated local observations using20ms HTTP demand
polling; browser polling/reload time is excluded. Exact data, trace and scope:
`build/source-index-data/{reader-proof,stage-timings,qualification}.json`.
The prose run exposed stale debug counters for the prior example batch; those
counters are reset now. The recorded generator execution flags were correct.

The separate dependency-edge agent's safe manifest patch is integrated: navbar
source dependencies come from its normal compiler manifest, and capability status
source comes from its generator manifest, with cold-bootstrap fallbacks. Freshly
discovered inputs are installed after generation so the next edit follows them.
Its proposed lexical GSX scan was rejected; custom provider tables still await
ordinary compiler reference metadata. B335 remains partial; next proposed work
is reducing repeated example-declaration/path materialization (the remaining
~1.37s generator path), without weakening source/output checks.

## Reuse example declarations within a preparation pass — December30

Profiling isolated repeated task receipt parsing and Path.resolve calls. The
example preparation now shares one validated declarations/targets/bootstrap
snapshot, resolving repeated paths once within that snapshot. After the native
generator action it reads fresh declarations and targets before doit records
outputs and the watch graph installs edges. Nothing is cached across edits;
symlink containment, missing-file validation and changed-output checks remain.

The existing focused preparation and real example-node checks pass, including
one dirty module, missing-target repair, unchanged unrelated bytes/mtimes and
two receipt loads around generation. Three unprofiled helper measurements have
median 0.430s before and 0.058s after. Warm local edit measurements (non-isolated,
20ms HTTP demand polling, browser reload excluded) now give:

| Change | Save to compiler inputs | Inputs to output ready | Requested route build | Total |
| --- | ---: | ---: | ---: | ---: |
| Example edit | 0.701s | 0.710s | 0.223s | 1.411s |
| Example restoration | 0.688s | 0.683s | 0.203s | 1.370s |

The earlier comparable edit was 1.374s + 0.677s = 2.051s. The change improves
producer work; no compiler speedup is claimed. Source and Learn show the marker,
restore removes it, and the host executable inode/mtime/hash stays unchanged.
Evidence and profiling: build/example-declaration-reuse/qualification.json and
stage-timings.json. The remaining include-selection input still includes full
example manifest metadata; reducing that to declared providers is a separate
proposed increment, not implemented here.

## Three-lane include, inventory and Source update — December30

The include graph now has a derived metadata-only projection: module paths,
symbols/requires, and catalog route/component/source/preview providers. Module
content hashes and aggregate bytes do not dirty this projection. Ordinary
Markdown reference/route/layout requests remain dependencies. Cold/changed graph
selection retains the complete provenance validation; generation, export and
the compiler still check actual content. The focused doit test checks SHA-only
reuse, requires changes and missing-output repair. No Python GSX parser is added.

The compiler reuses the source-key scan for the immediate pre-build authored
fence, for both coordinator paths. It retains a fresh post-build scan and the
existing notification/generation checks. The real on-demand watcher test passes
including add/remove discovery, save/revert during preparation, last-good error
recovery, deferred unopened routes and shared dependencies. The edit trace has
three authored scans rather than four; further scans are not assumed removable.

Source data format2 stores one stable payloads/Component.json per captured entry
and a 134,777-byte manifest/revision rather than one 1,238,070-byte snapshot.
Partial generation rewrites only selected payloads; unchanged payload bytes are
still read/hashed for the compact manifest. The reader eagerly validates the
whole referenced set before accepting a new snapshot, preserving request pinning
and last-good behavior. It requires an exact safe payload name, checked digest
and the existing 16MiB total bound. Stable paths do not accumulate per-edit
history. Full source/aliases/map parity and all 247 entries/620 project files,
missing payload repair, readable traversal rejection and relocated checked
bundle resources pass. A manifest JSON escaping defect found on integration was
fixed before live publication; failed logs are retained.

| Change | Save to compiler inputs | Inputs to output ready | Requested route build | Total |
| --- | ---: | ---: | ---: | ---: |
| Prose edit | 0.186s | 0.667s | 0.193s | 0.853s |
| Example edit | 0.662s | 0.659s | 0.202s | 1.321s |
| Example restoration | 0.643s | 0.661s | 0.212s | 1.303s |

Previous example observation: 1.411s. These are warm local non-isolated
observations with 20ms HTTP demand polling; browser reload is excluded and
individual lane gains are not isolated. Source/learn output is verified, only
one display/payload changes, and host executable inode/mtime/hash stays fixed
through edits and restorations. Startup once rejected changing link inputs;
logs/prior native were retained, a producer-stopped key capture matched exactly,
and stable startup succeeded without weakening the guard. Temporary diagnostics
are removed and normal supervision on5575 is restored. Evidence:
build/three-watch-optimizations/{qualification,stage-timings}.json.
