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
2. `gandr dev --watch build/website-source` observes that project, selects changed
   routes, invokes GSX/Wasm compilation, links the native host when needed and
   publishes successful builds. Browser reload and CSS replacement use the
   normal native development transport.

The source producer uses metadata to notice changes, with cached content hashes
and directory membership checks. Publication checks source bytes. Source batches
write `source-generation` as pending before changing compiler inputs, then write
its completed identity after the source plan. The native builder rejects a
pending or changed generation. Identical source files retain their bytes and
modification times; generated compiler outputs are excluded from producer
ownership. A generated input plan is an internal build artifact, not a second
user-authored configuration format. Project configuration remains Goose.

Initial preparation checks the executable examples and builds specialized async
and other demo libraries. `website/build.py --prepare-only` stops before website
route compilation. `website/build.py` prepares these inputs, exports the source
project and calls the normal native build. `build/reactor` is then a shell
launcher that sets the project working directory and executes the actual binary
at `build/website-source/build/gandr/native`; it is not a second host build.
The website distribution packages that binary and its selected input/assets.

Ordinary Markdown, layout and page edits flow through the producer to the native
watcher. CSS replacement preserves existing DOM and reactive values. Other page
changes currently relink/restart the native host and reload the browser. Removing
that relink is deferred under B333; a resident compiler is separate B328 work.
The coordinator is resident, while individual GSX compiler invocations exit.

Changed documentation fences are re-extracted as source; development does not
fabricate documentation verification receipts. Strict website builds still run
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
