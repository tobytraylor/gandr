# Native route modules — B333

Implemented December18 for Linux-x64 filesystem-site development builds.
The normal installed `gandr dev --watch PROJECT` command compiles affected pages
into native shared libraries and updates the running server's route table.
There is no website-only compilation shortcut and no Python/Node consumer
requirement. Production build/export keeps the combined executable and SSG.
The minimal single-root profile keeps its existing backend replacement path;
state-preserving component replacement remains B120.

## Current architecture

The Goose site builder reuses its route discovery, GSX output, compiled Wasm
and full manifest/package dependency closure. Each native image contains the
real generated model, not a prerendered HTML capsule. ABI2 returns copied HTML,
head and initial-state bytes. Source/CSS snapshots and versioned Wasm are stored
as immutable data rather than compiled into a giant route dispatcher. The
small stable dispatcher lazily loads page code and exposes the existing host API.

Successful publication closes with fresh tool/input checks and atomic snapshot
promotion. The watcher promotes only after its independent source check, then
notifies browsers through a revision belonging to the same request snapshot.
Failed compilation or candidate validation leaves the last good snapshot live.
A native module-check subprocess validates exported ABI/schema/identity before
publication. Actual runtime/source manifests retain content hashes; default
native compiler/stdlib/checker fingerprints are captured once per build and
rechecked before publication. Directory fingerprinting includes nested helpers.

Each ABI2 call finishes synchronously before another module can be selected;
Goose references and program-owned frames never cross the C boundary. Head
extraction does not initialize/render the component; HTML/state initialization
runs once per request. Existing async server capabilities remain in the stable
host, which is not restarted for an ordinary page edit. This does not claim a
new generic async component ABI or new async lowering. The earlier ABI1 proof
below separately validates a pending module-owned stream across replacement.

## Accepted next step — on-demand development compilation

December29: Toby chooses on-demand compilation before multi-route native
grouping. The site generator continues producing ordinary route/source inputs;
Gandr's normal development coordinator owns demand, compilation and reload.
Implemented first slice: normal Linux filesystem-site `gandr dev --watch`
discovers all routes but builds only requested pages. Production remains eager.

| Situation | Required development behavior |
| --- | --- |
| Start dev server | Discover routes/inputs and start the host without compiling every page. |
| First uncached visit | Queue one route build, show development loading/error feedback, then load the actual SSR page automatically after successful publication. |
| Edit an input used by an open page | Notify invalidation; the dev client automatically requests its current route, triggering a needed build. Retain last-good content until the new revision is ready. |
| Edit a route with no browser request | Invalidate it; defer compilation until demand returns. |
| Shared layout/helper changes | Invalidate dependents; compile only those subsequently requested, including automatic requests by open pages. |
| CSS-only changes | Preserve existing stylesheet replacement and page state. |
| Failed or superseded build | Keep the previous publication, show diagnostics, and publish only a valid latest generation. |

Reuse the existing watcher, source-generation fencing, module loader and browser
reload client. Extend their protocol with input invalidation and per-route
freshness/ready/build/error replies. The browser's automatic refresh request is
the demand signal; the server need not maintain open-page leases or eagerly
compile on filesystem changes. A connected browser must not wait for a manual
navigation to request fresh output, or reload for an unchanged route merely
because another route's inputs changed. Invalidation alone is not publication.
First-visit loading must not advertise incomplete HTML/state/Wasm as a ready
application. No compiler should block the HTTP event loop; queue requests to the
coordinator and deduplicate work for matching route/input identities. Coalesce
repeated edits and keep existing immutable artifact URLs tied to their original
bytes. Produce the matching new HTML/state/Wasm set before the browser switches.

The implementation keeps one native module per demanded route. Retain
the existing four-route planner for later measurement rather than coupling it
to this change. Normal production build/check/export remain complete. This
uses full page reload for page updates; state-preserving component replacement
is separate under B120. Track remaining optimization under B338/B335.

The development client polls the existing transport every250ms. Its route
request checks a generation-scoped receipt and queues missing work; there is no
server-maintained open-tab registry. The native coordinator deduplicates requests,
compiles outside the HTTP process, and publishes the matching renderer/Wasm
snapshot before marking a route ready. Initial visits receive a small loading
document. Failed builds retain existing browser content and show the actual
compiler diagnostic in a text-only overlay. Resident-compiler stderr is captured
without recompiling a failed source to recover its diagnostic.

Coordinator settling now follows its25ms quiet deadline instead of a100ms tick;
unsettled source edits defer queued requests before generation selection. Child
completion polling is10ms during builds. Request notifications already wake
dispatch promptly; time before a request arrives includes the unchanged browser
polling phase. See `build/gandr-dispatch/qualification.json` for separate scopes.

Partial inventories use snapshot format3, allowing an unbuilt route without
native metadata. The loader also accepts existing complete format2 snapshots;
the C module ABI remains2. Native checksums/schema and tool/source/package/batch
fences remain. For producer-generated inputs, a completed batch token guards the
requested stage in addition to the helper's exact validation. Ordinary projects
retain authored-source guards. Requested builds skip the already-prepared host
stage; discovery still refreshes its dependencies before accepting new demand.
Discovery, source snapshots and some watcher hashing remain site-wide work.
Existing page-source-only edits now skip repeated discovery/host preparation
before demand. New/deleted routes, layouts, helpers and host configuration retain
the conservative preparation flow. Per-observation file digests are shared
across authored and live-dependency scans; private request-queue events do not
dirty sources. Requested builds retain exact validation and discovery. A late
edit is never absorbed into the accepted key at the end of a requested job.
The direct372-route page edit/restore diagnostic, with the website generator
paused, improved from5.80/4.87s to2.09/1.55s; this is not a quiet-machine benchmark.
See `build/gandr-input-loop/qualification.json` and
[direct-input timing scope](website-watch.md#direct-gandr-input-edit-path--december29).
The subsequent native-tool hash acceleration and route dependency observation
reuse reduce that same scope to1.31/0.84s; requested helper work is0.66/0.15s.
Full content checks and hash identities remain; evidence is
`build/gandr-input-hash/qualification.json`.
Switching away from the filesystem-site build profile stops that
coordinator with an explicit restart instruction; cross-profile watch migration
is not part of this slice.

Focused check: `npm test -- --on-demand-dev-only`. It starts with an invalid
unopened route and zero compiled pages, exercises two-tab demand deduplication,
unopened edits, state retention for an unaffected page, automatic reload/error/
repair, normalized navigation, route addition/removal discovery and one normal
all-route production build.
Evidence: `build/on-demand-dev/proof/checks.json`. The installed watch harness
delegates its filesystem profile to this same proof; the fresh installed-SDK
run was not performed for this increment. Current runtime proof is Chromium,
not a new Firefox/platform qualification or a full-suite result.

## Cached private runtime object — December29

The default Linux filesystem-site watcher now reuses upstream Goose's
`--emit-runtime` / `--header` C interface for eligible pages. It compiles one
checked PIC runtime object per project/toolchain/flags/environment identity,
then compiles and links only each changed page's C against that object.
The object is compiled with hidden symbol visibility. Each resulting page
library contains its own runtime definitions, TLS and state; this is build-time
reuse, with the existing module lifetime and copied-byte ABI2 contract intact.
The serving process has no new runtime-object file dependency.

The bounded fast path requires an empty Goose-package manifest, no browser refs,
a normal gcc/clang/cc path, and no custom Goose config/compiler/CFLAGS/LDFLAGS.
Other pages retain Goose's complete `build --debug --shared` driver. Shared GSX
still rejects native extern declarations and native build sidecars. This change
does not broaden that authoring profile or replace ordinary package/native
dependency handling. Production combined builds stay unchanged.

Runtime cache receipts verify the actual object bytes. A corrupt object is
regenerated; generated runtime source is checked around compilation. Page links
retain a fixed verified object digest and check it before/after use. Candidate
objects are atomically renamed and only successful compilations acquire cache
receipts. Compiler/tool/environment and final source/publication checks remain.
The generated runtime-version link symbol rejects mismatched Goose runtimes;
undefined symbols are rejected at link time. Module validation still checks the
exported ABI/schema/identity before publication. Module input/recipe identities
distinguish this backend from old self-contained cache entries.

Both Goose checked generation and C `-O0 -g` are retained. In the same372-route
direct-input observation, warm native module work falls from507ms to118ms:
about3ms runtime cache,11ms Goose-to-C,84ms C compile/link and1ms validation,
plus dependency/metadata work. Total requested helper time is277ms versus658ms;
save-to-visible is1.02s versus1.31s. Cached restore stays about0.83s. The first
visit pays about462ms once to build the runtime object. These are non-quiet
diagnostic observations for one text-only page, with the website generator
paused; no broad subsecond or precision benchmark claim is made.

The all-purpose runtime object includes worker support, so the observed debug
page library grows from545,136 to585,128 bytes. Browser bytes and production
delivery are unchanged. Broader package eligibility and runtime/disk-size work
remain follow-ups. Focused demand checks cover actual interactive native/Wasm
pages, multiple module loads, hidden runtime exports, object timestamp reuse,
corrupt-object repair, error retention, an ordinary-Goose-package fallback and
the normal production-build control. Evidence:
`build/gandr-native-profile/qualification.json`.

Both Awesome Goose and Goose Index were consulted again. Reuse the pinned
compiler's documented runtime-object interface and Gandr's existing native
cache/loader, without another runtime implementation or compiler checkout.

## Runtime lifetime

Goose installs process-wide fault handlers. The loader therefore retires only
the newest idle ABI2 image, in reverse initialization order. At the sixteen-image
bound it validates a temporary candidate, shuts that candidate down, retires the
old tail and initializes the replacement on the remaining handler chain. It
never unloads an arbitrary middle runtime. All returned bytes have already been
copied before another call can trigger retirement. Returning to a retained image
reuses it; a changed schema on that image cannot tear it down. Shutdown drains
transport work and closes page runtimes before the host's Goose runtime exits.

The sixteen-image resident cache can serve more than sixteen route/generation
identities without restarting. Its eviction policy favors simplicity over LRU.
Wasm/source/native disk artifacts remain content-addressed for old pages and
failure recovery; disk cleanup is a performance follow-up. Trusted library code
still runs in process and can terminate the host on a runtime trap. This is not
a sandbox. Initial page-library builds are additional work, so cold development
builds can be slower than the combined production build.

Custom native hosts declare the `module_loader` package at their Goose root,
initialize route metadata before reading it, invoke `page_routes::begin_request`
and `application_dev::begin_request(page_routes::development_revision())` before
handling a request, and invoke `page_routes::shutdown()` after transport drain.
The generic host and website host implement these hooks. SDK/library/host changes
can still require a host rebuild. General Wasm state HMR is separate.

## Verification and diagnostics

- Installed consumer test: fourteen observations across Chromium and Firefox,
  with Python/Node absent from app tooling. It verifies retained PID/executable,
  last-good errors, route addition/removal, transitive Goose helper invalidation,
  unrelated outputs, client resumption, CSS retention and a page over30KB.
- Actual259-route website/custom-host fixture: a Markdown edit reached HTTP in
  7.095s with unchanged native PID/binary/mtime and landing module. Six browser
  observations verify the landing counter and exact Markdown/layout/CSS/import
  Source bytes. The existing compiler-generated HTTP stream remains available.
- ABI2 loader proof:22generations through16slots, rejected candidate and retained
  reuse, with clean reverse-order shutdown.
- Production regression: nine mixed SSR/SSG/export checks and the existing ordered
  layout/cache test pass. No full test suite or other-framework benchmark run.

Evidence: build/b333-integration/{installed-watch-ready,retirement,
website-http-report.json,website-browser.log,production-ssg-final.log}.
The first complete website-module cold build with its declared database native
build environment took191.21s; a later cached-library host/API build took27.05s.
These are different cases from the7.095s edit. Timings are diagnostics without
quiet-machine/CPU-isolation claims; they are not published benchmark ranks.
The previous website watch reference was41.747s on an earlier source/SDK snapshot;
use a matched quiet comparison before deriving a public speedup claim.

The installed code is Goose plus the small native loader. Python scripts and
Node/browser harnesses under scripts/profiling and tests are contributor tools.
Both Goose community directories were rechecked; reuse remains upstream shared
exports and existing Gandr discovery/transport/tasks rather than a new dependency.
See [upstream exports](https://github.com/aardappel/goose/blob/master/docs/reference.md#export-fn).

## Initial isolated proof — historical record


The two-route Linux-x64 prototype keeps one Goose/libuv HTTP host running and
replaces a route's self-contained Goose shared library. It is a feasibility
proof for avoiding the full native-server relink on an ordinary page edit.
The installed `gandr dev --watch` path and production builds have not changed.
The website has not been migrated to this host.

## What executes

The route sources are [a.gsx](../../examples/development-modules/a.gsx) and
[b.gsx](../../examples/development-modules/b.gsx). The ordinary GSX compiler
emits each route's model and client. Upstream Goose builds the client Wasm and
an exported native shared library containing that same generated model. No
HTML is authored in the C loader or cached as a build-time rendering.

The prototype adapter accepts a bounded scalar request input, puts it into the
known `count` signal, settles its derived values and invokes generated HTML
serialization. Thus `/a?n=7` and `/a?n=11` produce different HTML at request
time. Its exact generated state bytes are included in the HTTP response.
The matching client Wasm resumes those bytes and handles the Increment event.
The proof executes Wasm in Node; this is not a browser navigation/HMR test.

`/stream/a?n=13` starts a canonical B003 typed task, immediately streams a
waiting fragment and asks the host for a libuv timer. When the event arrives,
the module resolves the task and streams the generated result and state. The
adapter is handwritten Goose around the generated synchronous model. This
proves module/task/transport lifetime together; it is not new GSX async lowering
or compiler-generated slot/patch rendering.

The host uses the existing server transport's copied writes, timer completion
status200, drain wakeups and disconnect events. It never acknowledges a module
packet until the transport accepts the copied bytes. Module memory, task tokens
and Goose references stay inside that module's runtime. Only scalar request IDs
and copied bytes cross the C boundary. Calls run on the event-loop/init thread.
The process can contain runtime helper threads; the observed process had two
threads, not a claim of a one-thread process.

## Replacement and validation

The contributor builder places each immutable generation in a new directory.
It writes source/schema/identity metadata, client Wasm and native image hashes,
then atomically updates a route's candidate pointer. An unchanged build checks
its cached artifacts and leaves the pointer's contents and timestamp unchanged.
An invalid GSX build leaves the previous pointer intact.

The running host's explicit local `/__reload/a` endpoint validates bounded
metadata and both artifact hashes, then loads the library with `RTLD_LOCAL`.
It checks its exported ABI version, state schema and bundle identity before
changing the current route slot. The hash check is artifact consistency, not
code signing or a security sandbox: locally built Goose/C code is trusted.

Each admitted request retains its original module slot. Publishing a replacement
changes new admissions only. Old streams, timer events and cancellation continue
through that original slot. Old state retains access to its matching Wasm.
Rejected ABI/schema/artifact candidates leave the previous module serving.
A failed candidate that initialized a Goose runtime is shut down while it is
still the newest runtime.

## Important runtime limit

The pinned Goose compiler supports `build --shared --header` and `export fn`.
Its actual generated C installs and restores process-wide SIGSEGV/SIGBUS handlers
for each self-contained runtime. Unloading an arbitrary retired runtime could
leave another runtime with a saved handler pointer into unmapped code.

Successful generations therefore stay loaded until host shutdown. After all
requests and transport handles drain, the loader calls `goose_exit` and `dlclose`
in reverse initialization order. Returning to a previously loaded generation
reuses its slot and runtime, rather than initializing the same image twice.
The initial table admits sixteen successful module generations in total,
including the initial routes; further distinct generations require a host
restart. Arbitrary unloading, a long-running eviction strategy and automatic
restart at the cap remain follow-up work. A trap or crash in trusted module code
can still terminate the process; this is not process isolation.

Consulted both [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index/). No qualified framework
reload dependency was identified. The reuse decision is upstream shared/export
facilities plus Gandr's existing transport and typed tasks, with a small Linux
platform loader. The export/lifecycle contract comes from the
[upstream Goose reference](https://github.com/aardappel/goose/blob/master/docs/reference.md#export-fn),
and the pinned binary's generated headers/C were inspected and exercised.

## Run the focused proof

```sh
python3 tests/native_route_modules.py
```

This contributor-only command needs the pinned tools and Node for the Wasm
proof. It exclusively owns reserved port5590, refuses an existing listener,
builds in a fresh `build/native-route-modules/<timestamp>` directory, preserves
logs and stops its own host in `finally`. It does not run the full suite,
publish benchmark numbers or write historical results.

To inspect the running proof manually:

```sh
python3 scripts/profiling/native_modules.py --build-host
(cd build/native-route-modules && ./host)
# Another terminal: edit build/native-route-modules/sources/a.gsx, then:
python3 scripts/profiling/native_modules.py --route a
curl http://127.0.0.1:5590/__reload/a
curl 'http://127.0.0.1:5590/a?n=7'
```

Only the first command builds the host. Module rebuilds use the same GSX/Goose
compilers as normal builds, but this driver is not yet the installed native
CLI/watch integration. The deliberately bounded adapter requires one source
file per route and a first scalar `count` signal. Imported/shared closures,
changing route membership, general props/context/server functions, arbitrary
state types and normal application configuration are integration work, not
supported by these two fixtures. Reject unsupported imported dependencies
rather than caching an incomplete dependency graph.

## Follow-up priority

1. Exercise a representative larger route and account for common-runtime/code
   duplication. Tiny-fixture latency is not a website build measurement.
2. Integrate through the normal Goose-written builder and watch process,
   reusing its complete dependency closure and fresh publication checks. Keep
   ordinary `build.goose`, route authoring and installed commands.
3. Define bounded restart/retirement behavior and changing route membership;
   evaluate a Goose runtime change or process boundary before promising unload.
4. Broaden async capabilities/state codecs, retained asset cleanup and browser
   reload checks. General state-preserving replacement remains B120.

Production can continue using the existing combined native executable. B328
resident compiler/parsing and B334 release optimization flags are separate work.

## Verified December18 result

Final frozen-source proof:
`build/native-route-modules/20261218T114545Z/report.json`.
All eleven checks pass; source hashes remained unchanged, host exit was0 and
reverse-order runtime shutdown completed. Logs, rejected candidates, native
headers, models, initial/streamed HTTP bytes and Wasm are retained alongside it.
The first pilot's timer-status mistake and superseded pilots remain in build/.

| Diagnostic | Final observation |
| --- | ---: |
| Initial stable host build |0.341s |
| Route A initial GSX + Wasm + native |0.886s |
| Route B initial GSX + Wasm + native |1.085s |
| Unchanged route artifact reuse |0.00077s |
| Edited route build |1.074s |
| Edit through successful new HTTP response |1.124s |
| Native shared image per tiny route |602,080bytes |
| Client Wasm, old / new |21,348 /21,352bytes |

These are functional-proof diagnostics without a quiet-machine or CPU-isolation
claim. They are **not** a direct speedup measurement against the earlier259-route
website's37.989s rebuild: the sources and workloads differ.

The process snapshots grew from3,584KiB to4,608KiB resident memory across the
two-to-three-module exercise. Virtual address space grew from35,674,080KiB to
44,067,156KiB, about8GiB extra reserved address space. Virtual reservation is not
resident RAM, and these snapshots also include requests/buffer growth; they do
not isolate a module's allocation cost. The duplication and sixteen-generation
bound make full-site rollout a separate decision after representative evidence.
