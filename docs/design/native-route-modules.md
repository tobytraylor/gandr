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
