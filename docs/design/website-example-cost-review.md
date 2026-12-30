# Website example and publication cost review — December27

First pass under B045, requested after the production website update. Reviewed
source at `caf1fdc` and the completed December27 publication. No compiler,
website build, test suite, SDK package or deployment was run for this review.
Counts and section-byte measurements are in
`build/website-redundancy-review/inventory.json`.

Follow-up implementation: static and watched page Source views now omit the
two global files and link to `/source/components`, which still displays their
exact bytes. Page/layout/local CSS and original definition indices remain.
The existing native Source-navigation test compiles the actual renderer
functions and passes static/watch/shared checks. Existing browser expectations
now distinguish inline sources from the complete, hash-validated provenance.
No full website rebuild or production redeployment has been performed for this
change; the size figures below describe the previous completed export.

## Main findings

The clearest waste is repeated publication and prerequisite work, rather than
hundreds of identical authored examples. Compiling a highlighted Code viewer
does not typecheck the original example in its own compiler/host profile.
Those checks have a purpose, but their validated results should be reused when
their actual inputs have not changed.

| Priority | Redundancy | Evidence and proposed reduction |
| --- | --- | --- |
| 1 | Shared source is expanded on every page's Source view | All 538 `/source/page…` files embed the global CSS and shared components. These sections total 506,406,488 bytes. Link to the existing shared Source view instead; retain the page, layouts and page-specific CSS inline. This can remove roughly 505 MB before link overhead, without deleting a teaching example. |
| 2 | A website build also rebuilds distribution material | `website/build.py` always invokes SDK packaging, three installed-SDK previews and Learn preparation. `sdk_downloads.py` defaults to `package-tool-dist.py`, which replaces the conventional bundle, regenerates bindings and refreshes eight command launchers; SDK archiving then compresses the bundle again. Normal website builds should consume a selected validated SDK/download publication. Refresh these when SDK inputs change or delivery is explicitly requested. |
| 3 | Regression/proof programs run unconditionally during site preparation | `website/buildtools/site.py` directly runs dependency/module/record tests, independent-branch proofs and a ten-entry proof-builder table. For example, `async_dependencies.py` compiles and executes six native/Wasm cases plus JavaScript checks. Streams/tasks builders also build conformance programs beside their browser demos. Keep the proofs, but reuse matching receipts and compile the artifacts the site actually consumes. A prose/page edit should not rerun these unrelated suites. |
| 4 | Exact repeated builds in the same command chain | Async-checkbox preparation runs once in `website/build.py` and again through `tests/async_checkbox.py` in `site.py`. Each builder invocation compiles the same `client.goose` twice with the same options to different output paths: four client compiler invocations can become one plus a copy. Independent branches are built directly in the outer command and again inside `tests/independent_branches.py`. i18n generation is called directly and again by `build-i18n-gsx.py`. Share these results; retain the distinct runtime assertions. |
| 5 | Shared prerequisite invalidation is repository-wide | The 20 declarations in `session.py` already prevent some duplicate work, so simply deleting repeated `shared()` calls is not the fix. Their source/tool fingerprints are conservative and cover most authored files, not each example's dependency closure. An unrelated source change can invalidate every shared prerequisite. Use the existing cache with narrower declared inputs and preserve source/output validation. |
| 6 | Learn preparation has one bulk cache key | `learn_projects.py` has a useful whole-inventory hit, and the exporter already merges equal source/context identities. On a miss it invokes the full preparation: copying sources, trying applicable SDK check/build commands and packaging projects. Use per-project source/context/recipe/SDK receipts so one changed example does not repeat the whole batch. Also avoid running `gslearn` both directly and through `refresh-learn-example-inventory.py`. |

These are separate costs: the first primarily reduces native source rendering,
export and upload; the second through sixth reduce preparation/compilation.
None is a measured end-to-end build speedup yet. The existing deployment log
records 386.13 seconds for asset upload, including a retry; that is not the
website compiler's elapsed time. Existing preparation logs do not supply a
reliable per-stage timing breakdown.

## Size and example inventory

- 2,851 physical exported files: 594,164,365 uncompressed bytes. This includes
  source-browser output, not just the pages a visitor ordinarily downloads.
- 538 page Source views: 516,716,994 bytes, about 87% of that export.
- Each includes 638,280 bytes of highlighted global CSS and about 303 KB of
  highlighted shared components. The CSS section is byte-identical in all
  538 views; component sections differ only among four rendered variants.
  Inspecting repeated sections matters: whole-file deduplication alone finds
  only about 5.53 MB of redundant bytes because the page-specific portions vary.
- 244 catalog entries have distinct primary source paths. This does not prove
  every lesson is pedagogically distinct, but there is no simple repeated-primary
  catalog list to delete.
- 169 Learn projects serve 211 associations across 73 lessons. Of these, 47
  are verified default-profile projects, six are native Goose programs and 116
  are explicitly source-only. Do not describe all 169 as successful full builds.
  Reused source/context identities already share one leaf across lessons.
- The source-only Learn ZIPs total about 1.37 MB. They are not the main export
  size problem. Independently runnable extracted projects legitimately need
  their source dependencies; avoid breaking them to save small copies.

## Authored examples: obvious versus superficial duplication

An exact-content scan of tracked GSX/Goose example sources, excluding the
numbered Learn project copies and files of 100 bytes or less, found one group:
`examples/async_effects/Functions.gsx` and `CleanupFunctions.gsx`. These are the
same small async capability wrapper. They can share one helper input when
that feature is next touched, but merging them has negligible website impact.

Numbered Learn project trees contain copies of contributor sources. These are
the editable project distribution, not extra catalog entries automatically
compiled by the website route builder. Review their authoring/distribution
arrangement separately; do not automatically delete them or substitute links
that make downloaded projects depend on a repository checkout.

The three counters also teach different things: `website/snippets/Counter.gsx`
is a compact introduction/landing example; `examples/reactivity/Counter.gsx`
demonstrates two seeded instances and queued updates; and
`examples/components/ReactiveCounter.gsx` demonstrates live props/callbacks
across component boundaries. Similar-looking controls alone are insufficient
grounds to remove them.

Existing per-route include selection is already implemented in
`source_project.py` and the include planner. The generated 3.8 MB aggregate
Code-view source is not evidence that every route compiles all 244 examples.
There is still a shared snippets include on every route; reducing that broad
dependency belongs to the existing B335 follow-up, after the obvious cuts.

## Next implementation order

The repeated global Source sections are removed in source, with focused native
evidence in `build/website-redundancy-review/source-view-proof.json`.
Next separate reusable website prerequisites/downloads from their refresh
commands, starting with the exact duplicate checkbox/branch/i18n operations.
Keep clean builds able to obtain required missing artifacts and stale inputs
unable to claim success. Use one focused check per changed behavior and a
targeted cached rebuild when appropriate; do not use another full publication
as the default development test.

December27 exact-repeat follow-up: the outer website command no longer builds
checkbox/independent branches before their inner proofs do the same work.
Checkbox client Wasm is compiled once and copied to its public location;
conformance Wasm remains a separate target. The site and application helper
omit redundant i18n generation calls, and the i18n generator validates its
input/generator/output hashes before reuse. Runtime proof assertions remain.
Focused checkbox, independent-branch, generated-message and i18n cache checks
pass under `build/website-exact-repeats/`. This does not claim all remaining
website prerequisites are incremental or measure a full website speedup.

## Second pass: other places the same teaching material is built

December27 decision: Toby explicitly accepts the single extra counter build in
the compilation walkthrough. Leave it unchanged. The other three items below
are now addressed in source, with focused evidence described after the list.

1. **Compilation walkthrough versus live demo:** `build-solid.py` compiles
   `examples/reactivity/Counter.gsx`; `build-compilation-examples.py` compiles it
   again for its generated-output walkthrough. The walkthrough needs generated
   code and an execution trace, but should consume an equivalent validated model
   where compiler options/namespace agree, or share its build stage. Its async
   walkthrough is a different input (`AsyncParentChild.gsx`), so it is not an
   identical rebuild of `StaticComponents.gsx` merely because both are async.
2. **Documentation proof versus inline preview route:** `tools/doctest.goose`
   emits GSX/native/client-Wasm commands for a documentation case.
   `test-doc-examples.py` then publishes `preview.gsx` for site route compilation.
   Three current Markdown previews therefore compile the teaching component in
   verification and in its preview route. Reuse a matched verified preview
   artifact or combine artifact production; wrapper/root/schema differences
   must be checked before reusing a binary. The landing snippet is also compiled
   in documentation verification and as part of the landing page; it is already
   one authored source, not two handwritten examples.
3. **Application publication wrapper versus feature builder:**
   `build-application-examples.py` invokes a feature's proof builder, then builds
   its browser image and compiles `client.goose` again. For example,
   `build-record-effect.py` already creates `client.wasm`; the wrapper compiles
   that client into the public path. A checked copy can replace that compiler
   call when inputs/options match. This wrapper is a separate publication-proof
   workflow, not an extra step automatically invoked by `website/build.py`.
4. **Learn SDK checks versus contributor proofs:** the same canonical examples
   may also be compiled inside relocated, installed-SDK project checks. This
   has a different purpose and tool/source context. Retain that delivery check,
   but run/cache it by project and SDK identity rather than every website edit.

The catalog generator itself reads source and validates existing receipts; it
does not secretly execute every example test. Existing native/Wasm targets,
different root/namespace/profile builds, and per-route cache hits must not be
counted as interchangeable binaries or fresh full rebuilds without evidence.

### Selected reuse changes implemented

- Markdown verification now produces preview HTML/state alongside its client
  Wasm. The existing checked preview host serves that trio directly, and both
  website preparation paths omit the extra preview-route mount. No second GSX
  or Wasm compilation is needed for those previews.
- The application-publication wrapper reuses a client artifact produced during
  the current feature-builder run. It copies a private client to the public
  path where needed; unchanged old artifacts are not assumed valid, malformed
  fresh Wasm fails, and profiles that produce no usable client still compile
  one. The modules profile retains its separate compile because it regenerates
  its canonical client after the proof.
- Successful installed-SDK checks have a separate per-project cache. Identity
  covers actual project files/context, recipe, checked SDK files, SDK path and
  relevant build environment. Evidence logs are hash-validated on reuse;
  failed checks are not cached. The whole-inventory fast path also includes the
  SDK identity so it cannot bypass SDK changes. SDK inputs are rechecked before
  publication. Cached checks do not copy build artifacts into source ZIPs.

Focused evidence: the three real Markdown previews compile once and the native
host serves their verified artifacts; the counter client resumes/increments
from that state. Record-effect publication reuses its feature-built Wasm. The
Learn project check records zero SDK commands on a warm pass, only two commands
(`check`/`build`) after changing one project, and rejection of a corrupted cached
log. Independent ZIP execution, source hashes and edit preservation remain.
See `build/website-prerequisite-reuse/qualification.json`. No whole-site build,
new SDK package or production deployment is part of these checks.

## Second pass: teaching-content consolidation candidates

The intended public teaching areas are complete apps, the landing component,
and Learn. Tests/compiler fixtures are not a fourth public collection. Some
of those narrow proof increments currently appear as individual Learn examples.

| Priority | Candidate | Consolidation proposal and retained distinctions |
| --- | --- | --- |
| 1 | Helper/import diagnostic examples | Move the small import-repair variants into a modules/diagnostics walkthrough with focused error/fix snippets. Keep actionable feedback documented for agents and retain package-identity/native-portable boundary coverage. Individual compiler regression cases need not each create a public example route. |
| 2 | Static Loading fallbacks | Teach no-prop, literal-prop and Children fallback composition as one progression. `StaticLoadingChildren.gsx` already includes named props, forwarding and an empty default. Preserve the scalar-type/budget/ownership tests; do not silently imply every supported prop case is demonstrated by that one file. |
| 3 | Basic callback type variants | Group zero-argument, bool and text callback variants under one callback lesson rather than separate top-level examples. Returning callbacks, ancestor context and keyed-row ownership have additional semantics and should remain distinct sections/examples. |
| 4 | Mutable async locals/record variants | Present scalar updates and owned record mutation coherently, with enum/text/nested examples as advanced sections. Keep cancellation, nominal type and copy-on-write regressions independently executable; do not merge incompatible compiler profiles into a fake single app. |

Keep the compact landing counter, the two-instance/queued-update counter and
the cross-component prop/callback counter: their intended lessons differ.
Likewise, ordinary Loading, streamed Loading, handled failures and server-backed
Loading are not duplicate features. No teaching pages or regression fixtures
have been deleted in this pass. Consolidation needs references/download mappings
updated together and a representative example selected for each retained lesson.

Consulted [Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index), alongside the existing
ecosystem review. This pass recommends reuse of Gandr's existing cache,
receipts, source views and include planner. No new dependency, task scheduler
or build-system migration is needed to remove the identified repetition.

## December27 follow-up: prerequisite, SDK and isolated-preview caches

Implemented in the website orchestration, not in the GSX compiler's reactive
scheduler. Shared prerequisite stages now declare their example roots alongside
shared compiler/runtime/tooling inputs instead of fingerprinting the entire
repository. Directory inventories track added/deleted imports. Page content,
ordinary lesson prose and unrelated examples no longer invalidate those stages;
shared tooling/tests remain conservatively grouped. The separate B335 shared
snippet include and B336 native-host dependency work are still open.

Fifteen previously unconditional verification programs now use the existing
checked stage cache, with durable success logs and output-tree hashes. The
selected documentation checker is also cached against its registry, listed
sources, compiler/tooling, package inputs and SQLite dependencies. Missing or
changed output bytes invalidate reuse; failed commands publish no successful
cache entry. Cheap API-link checks still run normally. This does not claim that
every remaining website preparation command is cached.

SDK assembly and SDK download archiving are separate cached stages. Assembly
tracks shipped/framework sources, guide cards, packaging/bootstrap scripts,
templates, toolchains and packaging environment, rather than website prose.
Archive reuse checks the actual selected bundle and downloadable output bytes;
installer base URL is part of its identity. Existing immutable archive collision
checks remain. The first run primes these caches; it does not silently adopt an
unverified older bundle. The generated native download handler is written only
when its content changes.

The three installed-SDK previews are `/demos/i18n`, `/demos/enum-callback` and
`/demos/record-text-arguments`. Each now has its own cache keyed by its real
source/package, SDK files/executable modes, compiler environment and recipe.
They keep their native behavior checks and matched HTML/state/Wasm assets.
A corrupt preview rebuilds only that preview. Unchanged publication metadata
retains its mtime. `--rebuild-prerequisites` forces these stages too; the focused
SDK/preview commands also accept `--rebuild`.

Focused evidence is under `build/website-cache-followup/`: the real three
previews build once, all reuse on a warm pass, and corruption of the i18n body
rebuilds only i18n. A real record-effect native/O2 proof and one selected
Goose documentation rejection/display publication reuse successfully. The
existing coordinator check covers scoped input edits/additions/deletions,
output integrity and failure/force behavior. A tiny SDK producer with the real
archive writer verifies warm reuse, website-prose independence, source/output
invalidation and immutable archive rejection without recompiling the full SDK.
No full website build, full test suite, deployment or speedup claim accompanies
this increment. Teaching-content consolidation remains a separate review.


## Detailed Learning comparison

The [ranked content review](learning-example-redundancy-review.md) now inventories
all 244 current catalog entries and compares the actual source/lesson content
in ten consolidation candidates. The clearest immediate overlaps are the
repeated Goose foundation blocks in Meet Gandr and the two controlled-text
previews in the same lesson. Static fallbacks, effect cleanup, callback type
variants and helper repairs should be grouped into coherent progressions while
preserving their source cases and distinct contracts. The three counters and
three complete apps remain intentionally separate. This review changes no
example source, route, project/download mapping or test, and runs no builds.


Toby subsequently approved the seven recommendations in the review response.
They are implemented as the overview cleanup and six coherent walkthroughs;
25 former peer cases are source sections, with one primary preview per
walkthrough. The detailed review records the exact kept distinctions and
focused checks. This is an editorial/route-presentation reduction, not a new
end-to-end build timing claim. The subsequent approved outside-site retirement
and its focused evidence are recorded in
[examples-outside-website-review.md](examples-outside-website-review.md).

## Remaining work before the next rebuild — December27

A read-only pass found these remaining opportunities in priority order. These
are source-traced findings, not measured build-time savings; no website build
ran during this pass.

1. **Cache the remaining outer demo producers.** `website/build.py` still
   invokes many builders directly, outside `BuildSession`: Solid examples,
   streams/tasks, several async/boundary profiles, actions and core examples.
   For example, `build-solid.py` invokes GooseW for each translated demo and
   builds its native parity fixture each time. The earlier shared-stage cache
   covers only part of this outer sequence. Reuse the existing coordinator and
   exact input/output checks, rather than inventing a second cache. A script
   invocation alone is not evidence of a full compiler rebuild, but these
   explicit compiler/fixture calls should not be launched when a validated
   producer result is unchanged.
2. **Keep test-only fixture builds out of routine website preparation.**
   `build-streams.py` and `build-tasks.py` each compile native and Wasm
   conformance binaries as well as their served client. The website does not
   consume those four conformance outputs. Solid preparation also builds native
   parity fixtures. Retain these for their focused test commands; separate
   artifact production from test-only outputs in the normal site path.
3. **Narrow common prerequisite inputs further.** `COMMON_INPUTS` in
   `website/buildtools/session.py` still includes all tests, website hosts,
   catalog/documentation tooling and build scripts. Deleting the obsolete
   teaching-style test therefore changes unrelated shared-stage identities.
   Declare the actual test/recipe/host inputs for each stage, retaining compiler,
   runtime, toolchain and relevant transitive dependencies. Do not solve this by
   accepting stale outputs or ignoring missing dependency information.

Larger changes remain B335/B336: selecting only referenced documentation
snippets instead of adding the aggregate to every route, and deriving the exact
native host input closure. Those deserve separate measured work rather than
delaying this rebuild with a compiler/dependency redesign. Likewise, the root
`--jobs` option explicitly says native route builds are currently sequential;
raising it is not an established speedup for that path. Reuse existing build
outputs, record stage durations on the next normal build, and avoid a clean or
forced-prerequisite build for this check. The cached generated-package identity
conflict recorded during retirement must still be resolved by normal generation
before publication.

### Implementation

All 31 remaining outer demo producer stages now use `BuildSession.producer` and
the existing content/output-validated cache. Each declares its generated trees,
public delivery files, application source roots, recipe and options. Missing or
changed public files still force a rebuild. This does not bypass strict example
publication checks.

Producer subprocesses set the internal `GANDR_WEBSITE_ARTIFACTS_ONLY=1` flag.
The Solid/keyed/core/focus native fixtures, task/stream/output conformance
binaries, scalar async test variants, async-signal dependency test, server-call
fixtures, record four-job test and refresh dependency proof are omitted there.
Direct builder invocations retain their test outputs by default. The normal
test runner prepares these binaries once when a consuming suite runs, instead
of relying on a prior website build to have produced them. Served clients and
native host/model sources remain part of website preparation.

Common inputs no longer include every script, test and website host module.
Recipes track their local Python/JS helpers and literal script/fixture inputs;
dynamic fixture roots are declared explicitly. Builders publishing canonical
profile metadata also use the Goose verification plan's exact source/test/host
input list, preserving that provenance without depending on unrelated tests.
Application roots, compiler/runtime packages, toolchains and their environment
controls remain conservative inputs. B335/B336 remain separate follow-ups.

Focused checks cover actual streams/tasks client builds without touching their
test binaries, plus separate-process producer reuse, helper edits, unrelated
test/script/host edits, output corruption and application membership changes.
The existing cache checks retain failure, force, compiler/environment and SQLite
dependency coverage. Website stage durations and total elapsed time are now
written to `build/website-build-timing.json`; individual producer/proof durations
are recorded in its prerequisite session.

### Clean build result — December28

The final local `website/build.py --bootstrap-examples` build passed for 535
routes in **259.42 seconds (4m19s)**. Website outputs and prerequisite caches
were cleared; installed toolchains/compiler bootstraps and independent SDK
bundle/delivery caches were retained. This is not a toolchain-install timing
or a strict release/browser qualification.

| Work | Seconds |
| --- | ---: |
| Outer demo preparation, source export and orchestration | 68.31 |
| Inner verification/content preparation | 60.92 |
| SDK bundle/download cache checks | 0.73 |
| Isolated previews | 1.83 |
| Learn preparation/validation | 32.42 |
| Native website build | 95.14 |

Small setup commands account for the remaining fraction of a second. An earlier
attempt performed fresh Learn delivery validation in 230.12 seconds before
page compilation exposed a broken comparison-guide link. That attempt is
retained separately and is not the successful clean timing. Both that unmapped
README link and an API-reference link were corrected before the final run.

The affected guide, three exact-source pages, preview links and retired-menu
404 pass over HTTP. The normal local development site is refreshed on 5575;
owned staging listeners are stopped. Watch mode prepares separate page shared
libraries on first startup; that work is outside the ordinary build timing.
The measured static native executable is retained separately from the watch
variant. Evidence and failed attempts: `build/dec27-clean-site/qualification.json`,
`timing.json`, `measured-build.json` and `local-refresh.json`. No remote deploy
or full test/browser campaign was run.

## Current size and remaining build work — December29

Read-only follow-up after the private backlog/design-page removal and selective
preview pass. The current local publication has **397 filesystem pages**, of
which 268 have browser modules. Twenty-one filesystem preview pages plus the
checked i18n preview retain 22 of the previous 44 preview URLs. The async teaching
animation now runs inside its Learn lesson. Measurements below use logical,
uncompressed byte sizes; native libraries and caches are not browser transfers.
No new full build, production export or performance benchmark was run for this
review. Evidence: `build/website-size-review/`.

| Current material | Size | Meaning |
| --- | ---: | --- |
| Active native page libraries | 303,522,792 bytes across 397 libraries | Local development renderers, loaded through the existing module host; not a download on every page visit. |
| Active filesystem-route Wasm | 8,777,616 bytes across the active route artifacts | Combined inventory, not one visitor's initial download; separately hosted application clients are additional assets. |
| Exported source-project inputs | 59,717,640 bytes | Includes the 22,063,361-byte SDK-download input group, about 9.29 MB of generated teaching display/source-map code and 6.93 MB of public assets. |
| Exported canonical example inputs | 564,029 bytes | Raw example code is a small fraction of these inputs. |
| Retained native development cache | 1,826,194,619 bytes | 2,522 library generations plus their generated wrappers/cache markers; only 397 are active. Retention needs current/rollback/in-flight/evidence protection before pruning. |

The previous Cloudflare export totals 84,121,830 bytes and predates these latest
cuts. It is historical context, not the size of a newly exported 397-page site.
Current HTTP samples are more useful for individual page weight: home 31,472
bytes, Features 131,328, async-request lesson 727,029, and animation source page
875,446. The latter still includes the highlighted **whole website stylesheet**
as one of its source tabs. Shared `/source/components` is 955,936 bytes, now
served once as a shared view rather than repeated inside every page Source.

### Recommended next increments

1. **Stop compiling 25 consolidated supporting-case pages.** Their content
   already lives in six owner walkthroughs and the native host canonicalizes
   their old example paths to the owner. Discovery still compiles the old wrapper
   pages and retains 13,671,552 bytes of otherwise unnecessary native libraries.
   Preserve old-link/source/export compatibility through the existing mappings
   or small redirect artifacts, without another GSX/native page per old case.
2. **Deduplicate dependency checks within each build, then narrow shared includes.**
   All 397 route manifests include `website/components.gsx` (62,257 bytes) and
   `build/doc-examples/snippets.gsx` (28,192 bytes); 324 also include the 106,304-byte
   generated navigation module. The complete per-route dependency lists repeat
   76,886,758 bytes from 4,156,918 unique source bytes in one validation pass.
   These are logical repeated bytes, not a measurement of physical disk I/O.
   Reuse checked per-build identities and a unique final verification pass while
   preserving change-during-build detection. Separately, select only required
   snippet/navigation definitions so one snippet edit does not invalidate every
   page. Prefer the existing include planner and cache to a new dependency system.
3. **Detach nine now-source-only proof stages from website preparation.**
   `modules-proof`, `server-record-parameters-proof`, `callback-reset-proof`,
   `nested-records-proof`, `record-callback-proof`, `enum-callback-proof`,
   `record-effect-proof`, `imported-record-proof` and `record-arguments-proof`
   are still requested by `website/buildtools/site.py`. Their dedicated preview
   consumers are gone. Trace remaining generated-output/receipt requirements,
   then keep feature tests as feature tests rather than prerequisites for
   displaying source. Existing caching helps warm builds; this still matters
   after invalidation and on clean preparation. Keep selected live examples,
   generated-output walkthroughs and executable Markdown proofs checked.
4. **Keep immutable downloads outside repeated page-edit capture.** The SDK
   archive group alone contributes about 22 MB of the 59.7 MB source snapshot.
   Ordinary export still reads/captures unchanged inputs. Reuse an explicitly
   validated immutable asset publication separately from changing source, keeping
   distribution completeness and existing asset/hash checks intact.
5. **Trim large source presentations and unnecessary decorative delivery.**
   Link the animation source page to shared global CSS instead of embedding it
   again. Consider loading the roughly 2.06 MB decorative graphics tree only on
   the landing page; current site chrome imports it on ordinary documentation
   pages too. That changes the decorative background, so discuss it separately.
   These target browser/export size; they are not major compiler speedups.
6. **Add bounded development-cache retention later.** Most of the 1.83 GB native
   module directory is earlier generations. Preserve explicit pins and active
   serving/rollback authority before offering dry-run pruning. This reduces disk
   growth, not the size of an ordinary rendered page.

The last logged fully warm build compiled no GSX/native pages: GSX selection and
cache checks took 1.60 s, Wasm checks 0.58 s, native module checks 2.01 s, and the
site-build helper 4.72 s overall. This excludes producer/export/browser reload.
The earlier actual one-line save-to-browser trace was 7.76 s; no new matching
end-to-end timing is claimed here. A broad changed-page build remains a different
case: recent preview/generator edits rebuilt many native libraries and relinked
the host. The existing completed full-build timing file is from December28 and
must not be presented as a fresh measurement of today's smaller site.

### Example-source review status

The refreshed inventory still finds 551 canonical non-numbered files, 457
explicitly registered source/project/doc inputs and 431 editable numbered Learn
workcopy files. Every canonical family has a website association. The 94 other
files include helpers, hosts, conformance controls and root browsing files;
25 are GSX files requiring individual caller review. Literal registration is
not a complete import graph: `Minimal.gsx`, for example, is used by the starter
and linked from Learn without a dedicated catalog page.

The exact-content scan finds only two small pairs above 100 bytes: the 119-byte
`FlushViewFunctions.gsx` / `async_app_state/Functions.gsx`, and 129-byte
`async_effects/Functions.gsx` / `CleanupFunctions.gsx`. Merging them would have
negligible website benefit and could make otherwise independent examples less
clear. Test-only branch/loop/conformance inputs can move to fixtures when their
callers are adjusted; reusable app support should stay with its app. Useful
unlisted record-argument or nested-list cases belong in existing walkthroughs,
not another crop of tiny pages. Do not delete the 94 merely for lacking literal
catalog registration. The earlier approved prototype/workcopy/source-fork
retirements were completed; see the current outside-site review.

### Implemented items1,2,4 — December29

Three isolated lanes produced the wrapper removal, dependency/planner reuse,
and immutable-download reuse, then were integrated and checked together.

| Change | Qualified result |
| --- | --- |
| Supporting-case wrappers |25 fewer compiled pages;397→372. Six owner walkthroughs and all source cases retained, with50 native/static Learn/Source aliases checked. Historical native cache generations are retained. |
| Shared dependency validation | Repeated source/package fingerprints memoized per build; fresh final file and directory-membership verification still rejects concurrent edits. Route/tool/output/generation checks remain. |
| Snippet includes |18 referenced consumers instead of unconditional inclusion by all397 former pages. Existing Goose planner selects by component origin/reference. |
| Immutable SDK payloads |22,059,606 bytes retained as independent validated copies; unchanged export made no full-payload reads of these source/destination assets. Discovery can still inspect small magic headers. |

One matched local text edit/restore was observed before and after this batch:

| Observation | Before | After |
| --- | ---: | ---: |
| Save to visible edit |8.97s|6.57s|
| Restore to visible original |7.68s|5.68s|
| Edit source-export completion |1.27s|1.03s|
| Restore source-export completion |1.10s|0.98s|

These are non-quiet diagnostic observations, not a benchmark ranking. The
changed page was rebuilt and371 other native pages reused; the native host was
reused. Narrowing shared dependencies caused a one-time broad cache rebuild,
separate from these warm-edit times. No full suite, clean build, SDK packaging
or deployment was run. Evidence: `build/website-opt-batch/qualification.json`.
Focused production-helper/mutation, include-cache, immutable-asset and source/
redirect checks pass; Chromium checks retained previews, exact source/copy and
legacy links on the actual local site.

Items3 and5 remain unimplemented: detach the nine source-only proof stages
from display preparation only after tracing their generated-output consumers;
consider sharing the animation's CSS and restricting decorative graphics only
after reviewing the visitor-facing change. Awesome Goose/Goose Index review
favored reusing the current planner, caches and export machinery for this batch;
no replacement dependency was added.
