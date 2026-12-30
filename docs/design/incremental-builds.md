# Incremental build stage cache

`B045` starts with a reusable conservative cache helper in
[`scripts/gandr_build_cache.py`](../../scripts/gandr_build_cache.py). It is
orchestration support used by the bounded Gandr CLI, not a compiler dependency graph
or a new language feature.

`run_cached_stage` receives a stage name, declared input files/directories,
declared output files, toolchain/profile/options context, a build callback, a
project root and a cache directory. Directory inputs are recursively hashed.
The key includes every input path and digest, output paths, context and cache
format. A cache hit is accepted only when every recorded output still exists and
has exactly its recorded digest; a missing or modified output forces a build.
Inputs may be explicitly declared outside the project root (for example a
shared framework checkout or pinned compiler tool); they are recorded with an
`@external/` canonical path identity. Outputs must stay inside the project
root. Symlink targets are resolved as part of the explicitly declared input,
and undeclared filesystem paths are never searched.

After the callback succeeds, inputs are hashed again. If a source or support
file changed while the stage was running, the stage fails and its cache marker
is not updated. The cache-hit path takes a second input snapshot immediately
before returning to close the corresponding small race. A callback failure
likewise leaves the prior marker untouched; a callback that partially overwrites
outputs will be rebuilt on the next invocation because the recorded hashes no
longer match.
New metadata is written through a temporary file and atomic replacement. Output
files themselves belong to the stage callback; the helper never rewrites them
on a cache hit.

This first slice intentionally uses declared roots instead of trying to infer
all Goose imports. A CLI may conservatively declare the application, shared
library, compiler/runtime and toolchain roots until the compiler emits a
dependency manifest. Over-declaration costs rebuilds; under-declaration risks
stale output and is therefore not permitted for a published stage contract.

The helper reports `built` or `reused`, a reason, the key and output paths so a
CLI can show an agent exactly why work ran. Build misses use stable, concise
reasons: `cache-entry-missing`, `declared-input-changed`,
`build-context-changed`, `output-missing`, `output-changed`,
`cache-format-changed` and `cache-entry-invalid` (with a conservative
`input-changed-during-check` race result). This makes a no-op/build decision
actionable without exposing cache internals or requiring a second diagnostic
tool. It does not run commands, choose a package manager, publish artifacts or claim precise dependency invalidation.

Run `python3 tests/build_cache.py` for mutation, shared-helper, options,
missing-output, failed-build, malformed-marker, concurrent-edit and actual
pinned Goose native/Wasm compiler checks. The B082 resumable starter uses four
stages: GSX lowering, browser Wasm, native host and assets. Its actual GSX compiler
executable, declared source/stdlib roots, options and output bytes participate in
reuse checks. CSS-only edits rebuild assets; unchanged valid stages retain their
output timestamps. General import-precise dependency discovery remains pending.

## Compiler bootstrap coordination

The `scripts/gsxc` wrapper uses [`compiler_bootstrap.py`](../../scripts/compiler_bootstrap.py)
for its generated native compiler. Under a per-output `fcntl` lock, the helper
checks declared compiler sources, its own source, launcher, upstream Goose
executable, standard library, exact command options and existing output bytes.
A waiter checks freshness after acquiring the lock. Warm calls preserve the
executable and metadata bytes/timestamps. A rebuild is written into a unique
temporary directory and atomically renamed over the target after a second input
snapshot succeeds. Failed commands, missing/empty/nonexecutable outputs and
observed source edits leave the previous executable and metadata intact. The lock
is released before the caller executes `gsxc`, so concurrent compiler runs are not
serialized.

SIGINT/SIGTERM interrupt lock waiting and terminate the owned build process group,
including stubborn descendants, before removing temporary files. Output paths
and declared inputs reject symlinks; unsupported file types are diagnosed.
The executable replacement is the commit point: if subsequent metadata publication
fails, the valid new executable remains, and mismatched metadata forces another
bootstrap. This is not a transaction spanning both files or general stage outputs.

This first slice is not a complete import graph or a platform-neutral process
supervisor. It uses POSIX locking/process groups and the pinned Linux Goose
toolchain. All nine Goose tool launchers use it: `gsxc`, `gandr`, `gbind`,
`gexample-verify`, `gscapabilities`, `gsdoc`, `gsexamples`, `gsroutes` and `gsxfmt`.
Tool bootstrap commands explicitly select the pinned native standard library
that is fingerprinted, so an unrelated `GOOSE_STDLIB` cannot select untracked
SDK sources. The external-project native build/check uses that same pinned SDK.
Their working directories, arguments, environment and formatter stdin remain
unchanged. Run `npm test -- --bootstrap-only` for deterministic concurrency,
cancellation, failure,
freshness and actual-wrapper/canonical-component checks. Linux `/proc` observations
confirm that the waiting helper reached its lock and canceled descendants exited.
The isolated wrapper checkout also checks cold/warm builds, a backdated source
edit, exact arguments with spaces/Unicode, cwd, runtime prefixes and stdin.

## Website build measurement

The [December 17 clean-build profile](website-build-timing.md) records an actual
6m7s build/package/startup result, disjoint stage timings and B045 follow-ups.
Its source and cache isolation, existing prerequisites and excluded publication
checks are explicit; it is not a typical one-component build time.

## Remaining measured build opportunities after static HTML merging

December17 discussion, still under partial B045; this does not start the next
implementation. Current observed clean build/package/startup is284.75s, with
149.02s page GSX,~90.7s example/tool/docs preparation and34.21s final native build.
Suggested order:

1. Qualify/cache or distribute the optimized checked compiler executable from
   the existing private trial; representative documentation compiles improved
   ~74–76%, not yet measured as a whole-site gain. Preserve compiler checks and
   portable toolchain provenance; account for its longer first compilation.
2. Avoid the second `load_source`/normalization/validation/hash in `module_load`
   when no imports could have replaced the source/parse context. Preserve import
   restoration, overlays, diagnostics, raw dependency hashes and change guards.
   This is a source-confirmed opportunity, not a measured saved-time result.
3. Bound parallel compilation of independent pages, with private per-page output,
   prebuilt/frozen tools, coordinator-owned manifests and exact source checks.
   Measure memory/CPU limits and bootstrap-lock contention; no linear speedup claim.
4. Reduce the generated example catalog each documentation page must parse, using
   canonical parsed dependencies/example annotations, or reusable parsed inputs.
   Keep standalone Markdown and exact Source provenance; avoid ad-hoc generated
   HTML parsing to discover required components.
5. Coordinate/correctly cache example targets across outer/inner builds. Fourteen
   identical commands repeated in the new cold run; later calls took9.23s. Most
   of the~90.7s is useful building/proof work, not proven redundant work. Warm
   unchanged builds have additional caching potential; don't remove verification
   or mix successful receipt claims from stale artifacts.

The earlier Goose directory/API review remains applicable: existing stdlib clocks
and build infrastructure are reused; Clutch/Goose-pprof remain optional unqualified
contributor candidates rather than a replacement for Gandr's source-graph/cache
contracts. No extra package manager or consumer runtime is proposed here.

## Import-free module source reuse — implemented December17

`module_load` now records whether it discovered import declarations and reloads
the source after dependency traversal only when imports exist. With no imports,
there was no recursive work to replace the source buffer/hash/parser context;
the existing source is used at the saved declaration position. Files with imports
retain the conservative restoration behavior, even when a dependency was cached.
The standalone compiler's later explicit entry-source load is unchanged.

Actual Linux inotify opens verify included/leaf files2→1; an import-free entry
with an include3→2; importing parent/root counts remain2/3. Model/client/manifest
bytes match the preserved old compiler in both graphs. CRLF/raw hashes and a
modified leaf invalidation are checked. The test is
`tests/module_source_loading.py`, included in the existing transitive-helper
runner group. Non-Linux runs retain artifact/hash checks without inotify counts.

Focused GSX/Goose module/native/Wasm/transitive checks, source diagnostics and
14 compiler LSP checks (including unsaved overlays) pass. An alternating three-
sample-per-variant direct compiler comparison gives Learn550–557ms→460ms and
effect reference553ms→454ms (~17–18%). Landing31ms→27ms. All generated outputs
match. This is a warm representative-page observation, not a whole-site build
measurement or a compiler executable flag change. Evidence:
`build/module-load-dec17/{read-counts,checks,timings}.json`. No full suite run.

## Website example-library parsing and parallel page scope

The documentation pipeline is separate from the compiler entry:
`tools/doctest.goose`/`gsdoc` extracts and verifies selected documentation sources;
`tools/examples.goose`/`gsexamples` reads canonical examples/catalog and emits
Code/Preview components. Python `scripts/test-doc-examples.py` and
`website/buildtools/site.py` orchestrate execution/builds. The compiler has
generic Markdown/example-fidelity handling, but does not contain the website's
catalog or run the website's full example-build pipeline for each page.

The current website build passes the same generated
`build/site-examples/examples.gsx` (~2.16MB) to every docs/sample/extension page
compilation. Every fresh compiler process parses those definitions. It then
lowers the components actually used by the page; parsing the catalog is not
re-running or rebuilding all example applications per page. Narrowing generated
includes/per-example modules belongs to website generation/planning.

Parallel pages are a moderate build-driver refactor, not a language change. The
per-page loop already has unique output directories/namespaces. Extract the job
and return local dependency/cache results to a coordinator, bound concurrent
compiler processes, retain deterministic manifests/source guards and cancel
owned work on failure. Audit bootstrap locking and memory before selecting a
default. The contributor Python driver and native consumer builder are distinct
implementations; parallelizing the website alone does not complete generic app
build scheduling. Neither parallelization nor catalog splitting was started.

## Checked optimized compiler executable (B327)

`scripts/gsxc` now bootstraps the native compiler with Goose `--debug` and a
selected GCC/Clang wrapper that appends C `-O2`. Goose's generated checks and C
`-g` remain enabled; application compilation options are unchanged. This profile
is for the compiler executable itself. It trades a longer first tool build for
faster subsequent invocations and is cached and included in SDK packaging.

The bootstrap records `checked-O2-v1`, the selected toolchain report, resolved C
compiler binary digest and exact wrapper command in its metadata. The existing
lock, source snapshots, temporary output and atomic executable replacement still
apply. Other tool launchers keep their existing settings. The qualified scope is
the current Linux SDK with GNU-style GCC/Clang, not every upstream Goose backend.
`tests/tool_bootstrap_wrappers.py` checks the profile and C compiler invalidation;
`tests/bootstrap.py` retains the process/failure/cache contract.

## Website page jobs and example includes (B045/B326)

The website builder accepts `--jobs 1` through `--jobs 16`, defaulting to the
smaller of four and the detected CPU count. `website/build.py` forwards this
setting to `website/buildtools/site.py`. Only independent page GSX and browser
Wasm compilations use this pool; shared generators, verification prerequisites,
route publication and the final native host build keep their ordered stages.
This is several compiler processes, not threads inside the compiler.

Tools bootstrap before the pool starts. Each page uses the frozen native compiler
with its own generated directory, Wasm destination, cache marker and `build.log`.
The coordinator gathers results in discovery order, checks source/dependency and
compiler hashes, then emits routing metadata. A failed job cancels queued work,
terminates and drains owned active process groups, and prevents a new route
manifest or successful report. Completed per-page artifacts may remain and are
revalidated through their hashes on the next build; the entire output tree is
not an atomic transaction. Existing successful metadata remains on failure.

`tools/examples.goose` emits per-example modules, per-symbol module requirements,
and primary page symbols alongside its aggregate. Python consumes those declared
requirements, the handwritten page/layout providers in
`website/buildtools/page_dependencies.py`, and explicit Markdown example
directives outside code fences. It does not parse GSX. The former separate native
include planner and its per-route discovery cache have been removed.

Each page still includes only its selected modules. Individual module hashes,
aggregate reconstruction and the declared input snapshot are checked before
publication; the compiler owns GSX imports, parsing and type checking. The
aggregate remains the source for documentation synchronization, and page cache
keys contain selected modules rather than the whole catalog. Doit skips unchanged
selection during watch; normal exports resolve and validate the declarations.

Reuse review: pinned doit handles dependency scheduling; Python standard JSON,
path and hashing tools consume existing generator metadata. No new library or
language syntax is needed. Run `python3 tests/website_example_includes.py` for
focused partition/declaration/Markdown checks and the website interpreter's
`tests/website_source_project.py` for export/reuse controls. Parallel page-job
checks remain separate from dependency selection.

### Compiler processes versus compiler threads

December29 current implementation: normal filesystem-site development builds
are request-driven under B338. Discovery prepares the host/inventory; browser
requests build selected route artifacts, with automatic refresh/error feedback.
The four-route partition planner below remains retained groundwork rather than
the current execution path. See [native route modules](native-route-modules.md#accepted-next-step--on-demand-development-compilation).

December22 B338 implementation is now authorized for the native development
module stage: a bounded worker pool and small compatible multi-route units.
The existing website page-job pool above remains a separate stage. Initial
units are limited to four static synchronous routes, with singleton fallback;
route artifacts and browser delivery stay separate. Source/tool fences,
per-route schema checks, deterministic unit membership, failure retention and
owned process draining are required before integration. This is in progress,
not a measured reduction in build time or a claim of compiler thread safety.

Reuse review: both Awesome Goose and Goose Index were consulted. The existing
`gandr_process_*` native capabilities and `page_jobs.py` ownership rules supply
the needed bounded execution mechanism. The earlier goose-process review
identifies direct-child supervision as insufficient for this process-group
contract; retain the deferred B302 migration rather than add a second scheduler
dependency. Grouping remains Gandr-specific wrapper/cache/loader work.

December17 discussion: a single-entry consumer build currently lowers its GSX
entry/import graph once, builds one native Goose server, and separately compiles
the browser Goose target to Wasm. A filesystem-routed project lowers per route,
compiles per interactive browser entry, then builds one combined native host.
These extra GSX invocations are not exclusive to documentation examples.

A project-wide compiler entry could load shared inputs once across several route
outputs. Compare that with finer incremental reuse and existing process-level
parallelism before attempting internal compiler threading. Independent parsing/
checking may eventually benefit, but shared mutable parser/AST storage would need
an explicit isolation design. Threading Gandr alone does not parallelize the
separate upstream Goose/C compilation of the combined native translation unit.
This review is scheduled under B328 for0.5 Benchmarks and Optimization, related
to B032/B045. It is not implementation authorization or a claim of current
compiler thread safety.

Keep route artifacts as separate outputs for page-specific Wasm delivery,
input-aware reuse and independent work scheduling. A process per route is the
current implementation strategy, not a permanent language requirement. A future
project-wide compiler process could preserve those outputs while sharing parsed
modules. The public user command remains one `gandr build` either way.

B045 itself covers reusable consumer/compiler build caching as well as website
work. The December17 increment coordinating repeated example verification and
build prerequisites between website/build.py and website/buildtools/site.py is
website-specific orchestration. It would not change language semantics or require
internal compiler threads; broader consumer build-graph work remains separate.

## Coordinated and persistent website prerequisites — B045 bounded increments

`website/buildtools/session.py` declares the14 shared example-build contracts
once. The outer website build and inner page builder reference those same stage
keys. Each outer invocation creates a fresh UUID registry under `build/` and
passes its identity to the inner process. The original increment supplied
sequential per-build coordination. The follow-up also reuses verified results
across separate website builds through `scripts/gandr_build_cache.py`.

A stage can reuse an earlier successful execution only when command, working
directory, authored-source digest, selected compiler/stdlib identities, supported
build-environment digest and every recorded output hash agree. Declared public
Wasm/CSS and generated metadata are checked alongside private build directories.
Inputs are checked again after execution; a failure, missing required output or
observed input mutation cannot create a success record. Environment values are
not stored. Existing independent proof commands and publication checks still run.
Standalone `scripts/build-site.py` uses the same persistent cache. Distinct
profile commands are not merged. Cache metadata lives under
`build/cache/website-prerequisites`; it does not replace the output artifacts.

Generated directory outputs are explicitly declared, with checked file inventory,
bytes and executable bits. Public Wasm/CSS outputs remain individually required.
SQLite header/library discovery must succeed before the database prerequisite can
persist; the first build without that metadata runs normally. Resolved shared
library aliases are checked as well. Source discovery is conservative, excluding
render-only Learn/Reference/contributor/design articles; extension guides remain
inputs because the UI prerequisite verifies its guide. The contributor API-link
registry is also included: it configures build checks and website proof plans.

Use `--rebuild-prerequisites` on `website/build.py`, `scripts/build-reactor.py`
or `scripts/build-site.py` to bypass persistent hits. A successful forced result
refreshes the cache, and duplicate calls in the same outer invocation still reuse
that verified execution. This option concerns the14 shared prerequisite contracts,
not every website stage or every example proof.

The session is deliberately conservative: source/output changes may require a
rerun. It is not a hermetic snapshot of the complete operating system or a
replacement for the capability's deeper tests. A per-stage POSIX lock serializes
persistent cache updates; concurrent complete website builds in the same output
tree are unsupported. Use isolated workspaces/output trees for those builds.
`tools/verification/profile_plan/profile_plan.goose` includes this helper as a
website build input, so existing publication receipts must match its bytes.

Run `python3 tests/website_build_coordination.py` for real-process checks of
reuse, output/source/environment/tool invalidation, mid-command mutations,
distinct arguments/cwd, required public artifacts, fresh invocation identities,
standalone execution and compatibility entry imports. Combined full-site and
Chromium/Firefox qualification is recorded in [website-build-timing.md](website-build-timing.md).

Run `python3 tests/website_prerequisite_cache.py` for separate-process persistent
reuse, source/tool/environment/output invalidation, directory/executable checks,
SQLite discovery and library changes, forced runs, failed-build retention and
the existing generic cache's strict file-output contract. These tests do not
claim a general consumer build graph or persistent verification of every example.
